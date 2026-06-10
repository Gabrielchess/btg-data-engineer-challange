"""
lambda/bronze/handler.py
-------------------------
Bronze layer: download the ANS CSV and land it raw in S3.

Input event (from Step Functions or manual test):
    {
        "source_url": "https://dadosabertos.ans.gov.br/.../pda-024-icb-TO-2025_08.zip",
        "competencia": "202508"          ← YYYYMM, used as S3 partition key
    }

Output (passed to next Step Functions state):
    {
        "bronze_key":  "bronze/ans/year=2025/month=08/beneficiarios.csv",
        "competencia": "202508",
        "row_count":   80000
    }
"""

from __future__ import annotations

import io
import os
import urllib.request
import zipfile
from datetime import datetime, timezone

import boto3

from shared.logger import PipelineLogger

BUCKET = os.environ["DATA_LAKE_BUCKET"]


def handler(event: dict, context) -> dict:
    log = PipelineLogger(layer="bronze", run_id=getattr(context, "aws_request_id", None))
    source_url  = event["source_url"]
    competencia = event["competencia"]              # e.g. "202508"
    year, month = competencia[:4], competencia[4:]

    # ── 1. Download ──────────────────────────────────────────────────────────
    with log.stage("download", url=source_url):
        with urllib.request.urlopen(source_url, timeout=120) as resp:
            raw = resp.read()
        log.metric("download_bytes", len(raw))

    # ── 2. Extract CSV from zip (or use directly if it's already a CSV) ──────
    with log.stage("extract"):
        if source_url.endswith(".zip"):
            with zipfile.ZipFile(io.BytesIO(raw)) as zf:
                csv_names = [n for n in zf.namelist() if n.lower().endswith(".csv")]
                if not csv_names:
                    raise ValueError(f"No CSV found in zip. Contents: {zf.namelist()}")
                csv_bytes = zf.read(csv_names[0])
                original_name = csv_names[0]
                log.info("Extracted", file=original_name, size_bytes=len(csv_bytes))
        else:
            csv_bytes = raw
            original_name = source_url.rsplit("/", 1)[-1]

    # ── 3. Upload raw CSV to Bronze (as-is, no transformations) ─────────────
    s3_key = f"bronze/ans/year={year}/month={month}/{original_name}"
    with log.stage("upload_to_s3", key=s3_key):
        s3 = boto3.client("s3")
        s3.put_object(
            Bucket=BUCKET,
            Key=s3_key,
            Body=csv_bytes,
            ContentType="text/csv",
            Metadata={
                "source_url":   source_url,
                "competencia":  competencia,
                "ingested_at":  datetime.now(timezone.utc).isoformat(),
            },
        )

    # Count rows (quick scan — just count newlines minus header)
    row_count = csv_bytes.count(b"\n") - 1
    log.metric("bronze_rows", row_count)
    log.info("Bronze complete", key=s3_key, rows=row_count)

    return {
        "bronze_key":  s3_key,
        "competencia": competencia,
        "row_count":   row_count,
    }
