"""
lambda/shared/data_quality.py
------------------------------
Lightweight DQ framework for pandas DataFrames.
Same semantics as the Spark version but zero Spark dependency.

Usage:
    from shared.data_quality import DQ, fail_on_critical

    results = (
        DQ(df, log)
        .check("not_null",       col="CD_OPERADORA",            critical=True)
        .check("not_null",       col="QT_BENEFICIARIOS_ATIVOS", critical=True)
        .check("positive",       col="QT_BENEFICIARIOS_ATIVOS")
        .check("min_rows",       n=1_000,                       critical=True)
        .check("no_duplicates",  cols=["CD_OPERADORA", "CD_MUNICIPIO"])
        .run()
    )
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from typing import TYPE_CHECKING, Any

import pandas as pd

if TYPE_CHECKING:
    from shared.logger import PipelineLogger


# ---------------------------------------------------------------------------
# Result object
# ---------------------------------------------------------------------------

@dataclass
class CheckResult:
    name: str
    passed: bool
    critical: bool
    details: dict = field(default_factory=dict)

    def __str__(self) -> str:
        icon = "✓" if self.passed else ("✗" if self.critical else "⚠")
        return f"{icon} [{self.name}] {self.details}"


class DQError(RuntimeError):
    """Raised when ≥1 critical check fails."""


# ---------------------------------------------------------------------------
# Runner (fluent API)
# ---------------------------------------------------------------------------

class DQ:
    def __init__(self, df: pd.DataFrame, log: "PipelineLogger"):
        self._df = df
        self._log = log
        self._pending: list[tuple[str, dict, bool]] = []

    def check(self, kind: str, critical: bool = False, **kwargs: Any) -> "DQ":
        self._pending.append((kind, kwargs, critical))
        return self

    def run(self) -> list[CheckResult]:
        results: list[CheckResult] = []
        failures: list[CheckResult] = []

        for kind, kwargs, critical in self._pending:
            result = self._run_one(kind, kwargs, critical)
            results.append(result)

            log_fn = self._log.info if result.passed else (
                self._log.error if critical else self._log.warning
            )
            log_fn(
                f"DQ {'PASS' if result.passed else 'FAIL'}: {result.name}",
                dq_check=result.name, dq_passed=result.passed,
                dq_critical=critical, **result.details,
            )
            if not result.passed and critical:
                failures.append(result)

        self._log.metric(
            "dq_checks_passed",
            sum(r.passed for r in results),
            total=len(results), critical_failures=len(failures),
        )

        if failures:
            raise DQError(
                f"Critical DQ failures: {json.dumps([str(r) for r in failures])}"
            )
        return results

    # ── Individual checks ────────────────────────────────────────────────────

    def _run_one(self, kind: str, kw: dict, critical: bool) -> CheckResult:
        df = self._df
        try:
            if kind == "not_null":
                col = kw["col"]
                if col not in df.columns:
                    return CheckResult(kind, False, critical, {"col": col, "error": f"column '{col}' not found. Available: {list(df.columns)}"})
                n = int(df[col].isna().sum())
                return CheckResult(kind, n == 0, critical, {"col": col, "null_count": n})

            elif kind == "positive":
                col = kw["col"]
                if col not in df.columns:
                    return CheckResult(kind, False, critical, {"col": col, "error": f"column '{col}' not found. Available: {list(df.columns)}"})
                n = int((df[col] <= 0).sum())
                return CheckResult(kind, n == 0, critical, {"col": col, "non_positive": n})

            elif kind == "non_negative":
                col = kw["col"]
                if col not in df.columns:
                    return CheckResult(kind, False, critical, {"col": col, "error": f"column '{col}' not found. Available: {list(df.columns)}"})
                n = int((df[col] < 0).sum())
                return CheckResult(kind, n == 0, critical, {"col": col, "negative_count": n})

            elif kind == "min_rows":
                total = len(df)
                ok = total >= kw["n"]
                return CheckResult(kind, ok, critical, {"rows": total, "min": kw["n"]})

            elif kind == "no_duplicates":
                cols = kw["cols"]
                total = len(df)
                distinct = df[cols].drop_duplicates().shape[0]
                dups = total - distinct
                return CheckResult(kind, dups == 0, critical, {"duplicates": dups, "cols": cols})

            elif kind == "allowed_values":
                col, allowed = kw["col"], kw["allowed"]
                invalid = int((~df[col].isin(allowed)).sum())
                return CheckResult(kind, invalid == 0, critical,
                                   {"col": col, "invalid_count": invalid})

            elif kind == "row_delta":
                baseline = kw.get("baseline", 0)
                threshold = kw.get("max_drop_pct", 20.0)
                if baseline == 0:
                    return CheckResult(kind, True, critical, {"note": "no baseline, skipped"})
                current = len(df)
                drop = max(0.0, (baseline - current) / baseline * 100)
                return CheckResult(kind, drop <= threshold, critical,
                                   {"baseline": baseline, "current": current, "drop_pct": round(drop, 2)})

            else:
                return CheckResult(kind, False, critical, {"error": f"unknown check kind: {kind}"})

        except Exception as exc:
            return CheckResult(kind, False, critical, {"error": str(exc)})
