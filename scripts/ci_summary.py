#!/usr/bin/env python3
"""Turn `flutter test --reporter json` + `flutter analyze` output into a summary.

Writes a machine-readable `test_results.json` (consumed by
scripts/test_benchmark.py), appends a Markdown summary to the GitHub job
summary, and optionally exports step outputs.

Usage:
    python3 scripts/ci_summary.py \
        --json test_report.json \
        --analyze analyze_output.txt \
        --out test_results.json \
        --commit abc1234 \
        --run-url https://github.com/o/r/actions/runs/1 \
        --github-output "$GITHUB_OUTPUT"
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import pathlib
import re
import sys

ANALYZE_LINE = re.compile(r"^\s*(error|warning|info)\s+•\s+(.*)$")


def parse_tests(path: str | None) -> tuple[int, int, list[str]]:
    total = passed = 0
    failures: list[str] = []
    if not path or not pathlib.Path(path).exists():
        return 0, 0, failures

    names: dict[int, str] = {}
    for raw in pathlib.Path(path).read_text(encoding="utf-8", errors="replace").splitlines():
        raw = raw.strip()
        if not raw.startswith("{"):
            continue
        try:
            event = json.loads(raw)
        except json.JSONDecodeError:
            continue

        kind = event.get("type")
        if kind == "testStart":
            test = event.get("test") or {}
            names[test.get("id")] = test.get("name", "unknown")
        elif kind == "testDone":
            if event.get("hidden"):
                continue
            total += 1
            if event.get("result") == "success":
                passed += 1
            else:
                failures.append(names.get(event.get("testID"), "unknown"))

    return total, passed, failures


def parse_analyze(path: str | None) -> tuple[int, int, int]:
    errors = warnings = infos = 0
    if not path or not pathlib.Path(path).exists():
        return 0, 0, 0

    for line in pathlib.Path(path).read_text(encoding="utf-8", errors="replace").splitlines():
        match = ANALYZE_LINE.match(line)
        if not match:
            continue
        level = match.group(1)
        if level == "error":
            errors += 1
        elif level == "warning":
            warnings += 1
        else:
            infos += 1

    return errors, warnings, infos


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", dest="test_json", default=None)
    parser.add_argument("--analyze", dest="analyze", default=None)
    parser.add_argument("--out", dest="out", default="test_results.json")
    parser.add_argument("--commit", default="")
    parser.add_argument("--run-url", default="")
    parser.add_argument("--github-output", default=None)
    args = parser.parse_args()

    total, passed, failures = parse_tests(args.test_json)
    errors, warnings, infos = parse_analyze(args.analyze)
    failed = total - passed
    if total == 0:
        # A crashed or empty run must never look like a clean pass.
        failed = max(failed, 1)

    results = {
        "generated_at": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d %H:%M UTC"),
        "commit": args.commit or os.environ.get("GITHUB_SHA", "")[:8],
        "run_url": args.run_url,
        "tests_total": total,
        "tests_passed": passed,
        "tests_failed": failed,
        "analyze_errors": errors,
        "analyze_warnings": warnings,
        "analyze_infos": infos,
    }

    pathlib.Path(args.out).write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")

    if args.github_output:
        with open(args.github_output, "a", encoding="utf-8") as handle:
            handle.write(f"tests_total={total}\n")
            handle.write(f"tests_passed={passed}\n")
            handle.write(f"tests_failed={failed}\n")
            handle.write(f"analyze_errors={errors}\n")

    gate = "✅ PASS" if failed == 0 and errors == 0 else "❌ FAIL"
    lines = [
        "## 🧪 Quality Gate",
        "",
        f"**Result:** {gate}",
        "",
        "| Check | Result |",
        "| :--- | :--- |",
        f"| Unit tests | {passed}/{total} passed |",
        f"| Analyzer errors | {errors} |",
        f"| Analyzer warnings | {warnings} |",
        f"| Analyzer infos | {infos} |",
    ]
    if failures:
        lines += ["", "**Failing tests:**", *[f"- `{name}`" for name in failures[:25]]]

    summary = "\n".join(lines) + "\n"
    print(summary)
    step_summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if step_summary:
        with open(step_summary, "a", encoding="utf-8") as handle:
            handle.write(summary)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
