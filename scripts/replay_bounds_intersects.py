"""Replay one pinned upstream recording against a freshly run MoonBit adapter."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / 'tests/conformance'
FAMILIES = ('bounds-intersects', 'bounds-join', 'bounds-contains', 'pixels-to-i32')
TARGETS = ('js', 'native', 'wasm', 'wasm-gc')


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f'duplicate key: {key}')
        result[key] = value
    return result


def decode(raw):
    return json.loads(raw, object_pairs_hook=unique)


def bound(path, digest):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError(f'{path.name}: SHA-256 differs from recorded binding')
    return raw


def coordinates(value, count=4):
    return isinstance(value, list) and len(value) == count and all(
        type(n) in (int, float) and math.isfinite(n) for n in value)


def valid(family, value):
    if family == 'pixels-to-i32':
        return type(value) in (int, float) and math.isfinite(value) and value == int(value)
    if family != 'bounds-join':
        return type(value) is bool
    return isinstance(value, dict) and value.keys() == {'join', 'union'} and all(
        coordinates(v) for v in value.values())


def oracle(manifest, revision):
    value = manifest.get('oracle')
    required = {'kind', 'zed_revision', 'gpui_features', 'toolchain', 'upstream_tests',
                'upstream_tests_passed', 'upstream_tests_ran', 'provenance_sha256'}
    if not isinstance(value, dict) or value.keys() != required:
        raise ValueError('recording manifest lacks a full-build oracle record')
    if value['kind'] != 'gpui-crate' or value['zed_revision'] != revision:
        raise ValueError('oracle is not the pinned GPUI crate build')
    if value['upstream_tests_passed'] is not True:
        raise ValueError('upstream GPUI tests did not pass for this recording')
    if value['gpui_features'] != ['test-support']:
        raise ValueError('oracle must build the pinned crate with test-support')
    toolchain = value['toolchain']
    if (not isinstance(toolchain, dict) or toolchain.keys() != {'rustc', 'cargo', 'host'}
            or not all(isinstance(toolchain[k], str) and toolchain[k] for k in toolchain)
            or not toolchain['rustc'].startswith('rustc ')):
        raise ValueError('oracle toolchain record is incomplete')
    for key in ('upstream_tests', 'provenance_sha256'):
        if not isinstance(value[key], str) or not value[key]:
            raise ValueError(f'oracle {key} is missing')
    if (not isinstance(value['upstream_tests_ran'], list) or len(value['upstream_tests_ran']) != 3
            or not all(isinstance(name, str) and name.startswith('geometry::tests::')
                       for name in value['upstream_tests_ran'])):
        raise ValueError('oracle upstream test list is incomplete')
    return value


def fixture(data, family):
    manifest = decode((data / f'{family}.json').read_bytes())
    attribution = 'upstream_symbol' if family == 'bounds-contains' else 'upstream_test'
    if manifest.keys() != {'source_revision', attribution, 'cases_sha256',
                           'reference_sha256', 'oracle'}:
        raise ValueError('invalid recording manifest')
    if not re.fullmatch('[0-9a-f]{40}', manifest['source_revision']):
        raise ValueError('invalid source revision')
    manifest['oracle'] = oracle(manifest, manifest['source_revision'])
    cases = decode(bound(data / (family.replace('-', '_') + '_cases.json'), manifest['cases_sha256']))
    if not isinstance(cases, list) or not cases:
        raise ValueError('empty or invalid case list')
    ids = []
    if family == 'pixels-to-i32':
        tokens = {'12.9', '-12.9', 'f32::MAX', 'f32::MIN', 'INFINITY', 'NEG_INFINITY', 'NAN'}
        for case in cases:
            if (case.keys() != {'id', 'token'} or case['id'] not in tokens
                    or case['token'] != case['id']):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    else:
        other, count = ('point', 2) if family == 'bounds-contains' else ('b', 4)
        for case in cases:
            if (case.keys() != {'id', 'a', other} or not isinstance(case['id'], str)
                    or not case['id'] or not coordinates(case['a']) or not coordinates(case[other], count)):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    if len(set(ids)) != len(ids):
        raise ValueError('duplicate input id')
    expected = {}
    for line in bound(data / f'{family}-reference.ndjson', manifest['reference_sha256']).splitlines():
        row = decode(line)
        key = row.pop('id')
        field = 'i32' if family == 'pixels-to-i32' else family.removeprefix('bounds-')
        value = row[field] if family != 'bounds-join' and row.keys() == {field} else row
        if key in expected or not valid(family, value):
            raise ValueError(f'duplicate or malformed reference: {key}')
        expected[key] = value
    if list(expected) != ids:
        raise ValueError('reference/input id or order drift')
    return manifest, cases, expected


def compare(family, expected, actual):
    if not isinstance(actual, dict):
        raise ValueError('candidate must return an observation map')
    return [{'id': key, 'expected': expected.get(key), 'actual': actual.get(key),
             'match': key in expected and valid(family, actual.get(key)) and expected[key] == actual[key]}
            for key in dict.fromkeys([*expected, *actual])]


def preserve(previous, cases, expected):
    _, old_cases, old_expected = previous
    current = {case['id']: case for case in cases}
    for old in old_cases:
        key = old['id']
        if current.get(key) != old or expected.get(key) != old_expected[key]:
            raise ValueError(f'prior passing case removed or changed: {key}')


def check_base(revision, family, cases, expected):
    path = 'tests/conformance/'
    tracked = command('git', 'ls-tree', '--name-only', revision, path + family + '.json')
    if not tracked:  # First introduction of this family.
        return
    with tempfile.TemporaryDirectory() as tmp:
        data = Path(tmp)
        for name in (family + '.json', family + '-reference.ndjson', family.replace('-', '_') + '_cases.json'):
            (data / name).write_bytes(subprocess.check_output(['git', 'show', f'{revision}:{path}{name}'], cwd=ROOT))
        preserve(fixture(data, family), cases, expected)


def command(*args):
    return subprocess.check_output(args, cwd=ROOT, text=True).strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target', choices=TARGETS, required=True)
    parser.add_argument('--family', choices=FAMILIES, default=FAMILIES[0])
    parser.add_argument('--report', type=Path, required=True)
    parser.add_argument('--baseline-ref', help='candidate base commit whose passing cases must be preserved')
    args = parser.parse_args()
    report = {'family': args.family, 'target': args.target, 'passed': False, 'results': []}
    try:
        report.update(candidate_revision=command('git', 'rev-parse', 'HEAD'),
                      candidate_dirty=bool(command('git', 'status', '--porcelain')),
                      toolchain=command('moon', 'version', '--all'))
        manifest, cases, expected = fixture(DATA, args.family)
        report.update(manifest)
        if args.baseline_ref:
            report['baseline_revision'] = command('git', 'rev-parse', '--verify', args.baseline_ref + '^{commit}')
            check_base(report['baseline_revision'], args.family, cases, expected)
        result = subprocess.run(['moon', 'run', 'examples/portable_conformance', '--target', args.target,
                                 '--', args.family, json.dumps(cases, separators=(',', ':'))],
                                cwd=ROOT, stdout=subprocess.PIPE, check=True)
        rows = compare(args.family, expected, decode(result.stdout))
        report.update(results=rows, passed=all(r['match'] for r in rows))
    except (ValueError, AttributeError, TypeError, KeyError, OSError, subprocess.SubprocessError) as exc:
        report['error'] = str(exc)
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2) + '\n')
    print(f'{args.target}/{args.family}: {sum(r["match"] for r in report["results"])}/{len(report["results"])} matched ({args.report})')
    if 'error' in report:
        print(report['error'], file=sys.stderr)
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    sys.exit(main())
