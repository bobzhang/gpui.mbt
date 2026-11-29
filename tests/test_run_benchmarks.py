"""Unit tests for headless benchmark statistics and baseline comparison."""

import contextlib
import importlib.util
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "run_benchmarks",
    ROOT / "scripts/run_benchmarks.py",
)
MOD = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
sys.modules[SPEC.name] = MOD
SPEC.loader.exec_module(MOD)


class RunBenchmarksTest(unittest.TestCase):
    def test_nearest_rank_percentile_and_summary(self):
        samples = [100 + i for i in range(30)]
        self.assertEqual(MOD.nearest_rank_percentile(samples, 0.50), 114)
        self.assertEqual(MOD.nearest_rank_percentile(samples, 0.95), 128)
        summary = MOD.summarize_workload(
            {
                "workload": "layout.large_tree",
                "warmup": 5,
                "samples_ns": list(reversed(samples)),
                "checksum": 42,
            }
        )
        self.assertEqual(summary["min_ns"], 100)
        self.assertEqual(summary["p50_ns"], 114)
        self.assertEqual(summary["p95_ns"], 128)
        self.assertEqual(summary["max_ns"], 129)
        self.assertEqual(summary["sample_count"], 30)

    def test_parse_benchmark_output_ignores_prelude_logs(self):
        stdout = "\n".join(
            [
                "Warning: some build note",
                '{"workload":"layout.large_tree","warmup":5,"samples_ns":[10,20,30],"checksum":7}',
                '{"workload":"scene.steady_frame","warmup":5,"samples_ns":[40,50,60],"checksum":9}',
            ]
        )
        parsed = MOD.parse_benchmark_output(stdout)
        self.assertEqual(sorted(parsed.keys()), ["layout.large_tree", "scene.steady_frame"])
        self.assertEqual(parsed["scene.steady_frame"]["p50_ns"], 50)

    def test_baseline_comparison_10_percent_boundary(self):
        baseline = {
            "workloads": {
                "layout.large_tree": {"p50_ns": 1000, "p95_ns": 2000},
            }
        }
        exact_boundary = {
            "layout.large_tree": {"p50_ns": 1100, "p95_ns": 2200},
        }
        status_ok, rows_ok = MOD.compare_against_baseline(exact_boundary, baseline)
        self.assertEqual(status_ok, "pass")
        self.assertEqual(rows_ok[0]["status"], "pass")

        regressed = {
            "layout.large_tree": {"p50_ns": 1101, "p95_ns": 2200},
        }
        status_bad, rows_bad = MOD.compare_against_baseline(regressed, baseline)
        self.assertEqual(status_bad, "regressed")
        self.assertEqual(rows_bad[0]["status"], "regressed")

        missing_baseline = {"workloads": {}}
        status_missing, rows_missing = MOD.compare_against_baseline(
            exact_boundary,
            missing_baseline,
        )
        self.assertEqual(status_missing, "regressed")
        self.assertEqual(rows_missing[0]["status"], "missing_in_baseline")

    def test_main_enforces_sample_floor_and_writes_no_baseline_report(self):
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as ctx:
            MOD.main(["--samples", "10"])
        self.assertNotEqual(ctx.exception.code, 0)

        fake_stdout = json.dumps(
            {
                "workload": "core.entity_churn",
                "warmup": 5,
                "samples_ns": [100 + i for i in range(30)],
                "checksum": 123,
            }
        )
        with tempfile.TemporaryDirectory() as tmp:
            out_path = Path(tmp) / "report.json"
            with mock.patch.object(
                MOD,
                "invoke_benchmark_binary",
                return_value=fake_stdout,
            ):
                rc = MOD.main(["--output", str(out_path)])
            self.assertEqual(rc, 0)
            report = json.loads(out_path.read_text(encoding="utf-8"))
            self.assertEqual(report["baseline_status"], "no_baseline")
            self.assertEqual(report["samples"], 30)
            self.assertEqual(
                report["workloads"]["core.entity_churn"]["p50_ns"],
                114,
            )

    def test_main_returns_nonzero_when_baseline_regresses(self):
        fake_stdout = json.dumps(
            {
                "workload": "core.entity_churn",
                "warmup": 5,
                "samples_ns": [1200 for _ in range(30)],
                "checksum": 123,
            }
        )
        with tempfile.TemporaryDirectory() as tmp:
            base_path = Path(tmp) / "baseline.json"
            out_path = Path(tmp) / "out.json"
            base_path.write_text(
                json.dumps(
                    {
                        "workloads": {
                            "core.entity_churn": {"p50_ns": 1000, "p95_ns": 1000},
                        }
                    }
                ),
                encoding="utf-8",
            )
            with mock.patch.object(
                MOD,
                "invoke_benchmark_binary",
                return_value=fake_stdout,
            ):
                rc = MOD.main(
                    ["--baseline", str(base_path), "--output", str(out_path)]
                )
            self.assertEqual(rc, 1)
            report = json.loads(out_path.read_text(encoding="utf-8"))
            self.assertEqual(report["baseline_status"], "regressed")
