"""
lambda/shared/logger.py
-----------------------
Structured JSON logger. Works in Lambda (stdout → CloudWatch Logs)
and locally (stdout). No external dependencies.

Usage:
    from shared.logger import PipelineLogger, StageTimer

    log = PipelineLogger(layer="silver")
    log.info("Starting", records=80_000)

    with log.stage("write_parquet"):
        df.to_parquet(path)
"""

from __future__ import annotations

import json
import os
import sys
import time
import traceback
from contextlib import contextmanager
from datetime import datetime, timezone
from typing import Any


class PipelineLogger:
    FUNCTION_NAME = os.environ.get("AWS_LAMBDA_FUNCTION_NAME", "local")

    def __init__(self, layer: str, run_id: str | None = None):
        self.layer = layer
        self.run_id = run_id or os.environ.get("AWS_REQUEST_ID", f"local-{int(time.time())}")
        self._t0 = time.monotonic()

    # ── Public API ────────────────────────────────────────────────────────────

    def info(self, msg: str, **kw: Any) -> None:
        self._emit("INFO", msg, **kw)

    def warning(self, msg: str, **kw: Any) -> None:
        self._emit("WARNING", msg, **kw)

    def error(self, msg: str, exc: Exception | None = None, **kw: Any) -> None:
        if exc:
            kw["traceback"] = traceback.format_exc()
        self._emit("ERROR", msg, **kw)

    def metric(self, name: str, value: int | float, unit: str = "Count", **kw: Any) -> None:
        self._emit("METRIC", name, metric_value=value, metric_unit=unit, **kw)

    @contextmanager
    def stage(self, name: str, **kw: Any):
        """Context manager — logs start/end/duration of a named pipeline stage."""
        self.info(f"▶ {name}", stage=name, **kw)
        t = time.monotonic()
        try:
            yield
        except Exception as exc:
            self.error(f"✗ {name} failed", exc=exc, stage=name,
                       duration_s=round(time.monotonic() - t, 3), **kw)
            raise
        self.info(f"✓ {name}", stage=name,
                  duration_s=round(time.monotonic() - t, 3), **kw)

    # ── Internal ──────────────────────────────────────────────────────────────

    def _emit(self, level: str, msg: str, **kw: Any) -> None:
        record = {
            "ts":       datetime.now(timezone.utc).isoformat(),
            "level":    level,
            "layer":    self.layer,
            "fn":       self.FUNCTION_NAME,
            "run_id":   self.run_id,
            "elapsed":  round(time.monotonic() - self._t0, 3),
            "msg":      msg,
        }
        record.update(kw)
        print(json.dumps(record, default=str), flush=True)
