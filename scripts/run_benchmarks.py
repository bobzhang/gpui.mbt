#!/usr/bin/env python3
"""Run gpui.mbt's headless MoonBit benchmark suite and emit JSON statistics."""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
from fractions import Fraction
import json
import math
from pathlib import Path
import platform
import subprocess
import sys
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SAMPLES = 30
DEFAULT_WARMUP = 5
DEFAULT_THRESHOLD_RATIO = 0.10


def nearest_rank_percentile(samples: list[int], fraction: float) -> int:
    if not samples:
        raise ValueError("samples must not be empty")
    if fraction <= 0.0 or fraction > 1.0:
        raise ValueError(f"fraction out of range (0, 1]: {fraction}")
    ordered = sorted(samples)
    rank = math.ceil(fraction * len(ordered))
    index = max(0, min(len(ordered) - 1, rank - 1))
    return ordered[index]


def summarize_workload(raw: dict[str, Any]) -> dict[str, Any]:
    workload = raw.get("workload")
    if not isinstance(workload, str) or not workload:
        raise ValueError("workload payload missing non-empty 'workload'")
    samples_raw = raw.get("samples_ns")
    if not isinstance(samples_raw, list) or not samples_raw:
        raise ValueError(f"{workload}: 'samples_ns' must be a non-empty list")
    samples: list[int] = []
    for value in samples_raw:
        if isinstance(value, bool) or not isinstance(value, int) or value < 0:
            raise ValueError(f"{workload}: invalid sample duration {value!r}")
        samples.append(value)
    warmup = raw.get("warmup", 0)
    checksum = raw.get("checksum", 0)
    if isinstance(warmup, bool) or not isinstance(warmup, int) or warmup < 0:
        raise ValueError(f"{workload}: invalid warmup count {warmup!r}")
    if isinstance(checksum, bool) or not isinstance(checksum, int):
        raise ValueError(f"{workload}: invalid checksum {checksum!r}")
    return {
        "workload": workload,
        "warmup": warmup,
        "sample_count": len(samples),
        "checksum": checksum,
        "min_ns": min(samples),
        "p50_ns": nearest_rank_percentile(samples, 0.50),
        "p95_ns": nearest_rank_percentile(samples, 0.95),
        "max_ns": max(samples),
        "samples_ns": samples,
    }


def parse_benchmark_output(stdout_text: str) -> dict[str, dict[str, Any]]:
    workloads: dict[str, dict[str, Any]] = {}
    for line in stdout_text.splitlines():
        stripped = line.strip()
        if not stripped.startswith("{"):
            continue
        payload = json.loads(stripped)
        if not isinstance(payload, dict) or "workload" not in payload:
            continue
        summary = summarize_workload(payload)
        name = summary["workload"]
        if name in workloads:
            raise ValueError(f"duplicate workload output for {name!r}")
        workloads[name] = summary
    if not workloads:
        raise ValueError("benchmark binary emitted no workload JSON lines")
    return workloads


def compare_against_baseline(
    workloads: dict[str, dict[str, Any]],
    baseline_report: dict[str, Any],
    threshold_ratio: float = DEFAULT_THRESHOLD_RATIO,
) -> tuple[str, list[dict[str, Any]]]:
    baseline_workloads = baseline_report.get("workloads")
    if not isinstance(baseline_workloads, dict):
        raise ValueError("baseline JSON missing 'workloads' object")
    max_factor = Fraction(1) + Fraction(str(threshold_ratio))
    comparisons: list[dict[str, Any]] = []
    any_regression = False

    for name, current in sorted(workloads.items()):
        base = baseline_workloads.get(name)
        if not isinstance(base, dict):
            any_regression = True
            comparisons.append(
                {
                    "workload": name,
                    "status": "missing_in_baseline",
                }
            )
            continue
        base_p50 = base.get("p50_ns")
        base_p95 = base.get("p95_ns")
        if (
            isinstance(base_p50, bool)
            or not isinstance(base_p50, int)
            or base_p50 <= 0
            or isinstance(base_p95, bool)
            or not isinstance(base_p95, int)
            or base_p95 <= 0
        ):
            raise ValueError(f"baseline {name!r} has invalid positive p50_ns/p95_ns")
        p50_regressed = Fraction(current["p50_ns"], base_p50) > max_factor
        p95_regressed = Fraction(current["p95_ns"], base_p95) > max_factor
        regressed = p50_regressed or p95_regressed
        if regressed:
            any_regression = True
        comparisons.append(
            {
                "workload": name,
                "status": "regressed" if regressed else "pass",
                "baseline_p50_ns": base_p50,
                "current_p50_ns": current["p50_ns"],
                "p50_ratio": round(current["p50_ns"] / base_p50, 4),
                "baseline_p95_ns": base_p95,
                "current_p95_ns": current["p95_ns"],
                "p95_ratio": round(current["p95_ns"] / base_p95, 4),
                "threshold_ratio": threshold_ratio,
            }
        )
    return ("regressed" if any_regression else "pass", comparisons)


def _capture_command(cmd: list[str], cwd: Path) -> str:
    try:
        completed = subprocess.run(
            cmd,
            cwd=cwd,
            text=True,
            capture_output=True,
            check=False,
        )
    except OSError:
        return "unknown"
    if completed.returncode != 0:
        return "unknown"
    lines = [line.strip() for line in completed.stdout.splitlines() if line.strip()]
    return lines[0] if lines else "unknown"


def build_report(
    workloads: dict[str, dict[str, Any]],
    *,
    samples: int,
    warmup: int,
    root: Path = ROOT,
    baseline_report: dict[str, Any] | None = None,
    threshold_ratio: float = DEFAULT_THRESHOLD_RATIO,
) -> dict[str, Any]:
    if baseline_report is None:
        baseline_status = "no_baseline"
        comparisons: list[dict[str, Any]] = []
    else:
        baseline_status, comparisons = compare_against_baseline(
            workloads,
            baseline_report,
            threshold_ratio=threshold_ratio,
        )
    return {
        "schema_version": 1,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "git_revision": _capture_command(["git", "rev-parse", "HEAD"], root),
        "platform": platform.system().lower(),
        "machine": platform.machine(),
        "moon_version": _capture_command(["moon", "version"], root),
        "samples": samples,
        "warmup": warmup,
        "baseline_status": baseline_status,
        "threshold_ratio": threshold_ratio,
        "comparisons": comparisons,
        "workloads": workloads,
    }


def invoke_benchmark_binary(
    *,
    root: Path = ROOT,
    samples: int = DEFAULT_SAMPLES,
    warmup: int = DEFAULT_WARMUP,
    workload: str | None = None,
) -> str:
    cmd = [
        "moon",
        "run",
        "--target",
        "native",
        "testing/benchmarks",
        "--",
        "--samples",
        str(samples),
        "--warmup",
        str(warmup),
    ]
    if workload is not None:
        cmd.extend(["--workload", workload])
    completed = subprocess.run(
        cmd,
        cwd=root,
        text=True,
        capture_output=True,
        check=False,
    )
    if completed.returncode != 0:
        raise RuntimeError(
            "benchmark command failed "
            f"(exit {completed.returncode}): {completed.stderr.strip() or completed.stdout.strip()}"
        )
    return completed.stdout


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--samples", type=int, default=DEFAULT_SAMPLES)
    parser.add_argument("--warmup", type=int, default=DEFAULT_WARMUP)
    parser.add_argument("--workload", default=None)
    parser.add_argument("--baseline", type=Path, default=None)
    parser.add_argument("--output", type=Path, default=None)
    parser.add_argument(
        "--threshold-ratio",
        type=float,
        default=DEFAULT_THRESHOLD_RATIO,
    )
    parser.add_argument(
        "--allow-short",
        action="store_true",
        help="Allow fewer than 30 samples (for diagnostic/smoke runs only).",
    )
    args = parser.parse_args(argv)

    if args.warmup <= 0:
        parser.error("--warmup must be positive")
    if args.samples <= 0:
        parser.error("--samples must be positive")
    if args.samples < DEFAULT_SAMPLES and not args.allow_short:
        parser.error(
            f"--samples must be >= {DEFAULT_SAMPLES} per docs/performance.md "
            "(pass --allow-short for short diagnostics)"
        )
    if args.threshold_ratio < 0.0:
        parser.error("--threshold-ratio must be non-negative")

    baseline_report: dict[str, Any] | None = None
    if args.baseline is not None:
        baseline_report = json.loads(args.baseline.read_text(encoding="utf-8"))

    stdout_text = invoke_benchmark_binary(
        root=ROOT,
        samples=args.samples,
        warmup=args.warmup,
        workload=args.workload,
    )
    workloads = parse_benchmark_output(stdout_text)
    report = build_report(
        workloads,
        samples=args.samples,
        warmup=args.warmup,
        root=ROOT,
        baseline_report=baseline_report,
        threshold_ratio=args.threshold_ratio,
    )
    rendered = json.dumps(report, indent=2, sort_keys=False) + "\n"
    if args.output is not None:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rendered, encoding="utf-8")
    else:
        sys.stdout.write(rendered)

    if report["baseline_status"] == "regressed":
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
