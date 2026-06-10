"""
lambda/shared/s3_io.py
-----------------------
Thin S3 helpers for reading/writing pandas DataFrames and raw bytes.
All functions are pure — they take boto3 clients injected from outside,
making them trivially testable with mocks.
"""

from __future__ import annotations

import io
from typing import Any

import boto3
import pandas as pd


# ---------------------------------------------------------------------------
# Read helpers
# ---------------------------------------------------------------------------

def read_csv_from_s3(bucket: str, key: str, **read_kwargs: Any) -> pd.DataFrame:
    """Download a CSV from S3 and return a DataFrame."""
    body = _get_object(bucket, key)
    return pd.read_csv(io.BytesIO(body), **read_kwargs)


def read_parquet_from_s3(bucket: str, prefix: str) -> pd.DataFrame:
    """
    Read all Parquet files under a prefix and concatenate them.
    Uses boto3 to list keys, downloads each file and reads with pandas.
    """
    s3 = boto3.client("s3")
    paginator = s3.get_paginator("list_objects_v2")
    pages = paginator.paginate(Bucket=bucket, Prefix=prefix.strip("/") + "/")

    frames = []
    for page in pages:
        for obj in page.get("Contents", []):
            key = obj["Key"]
            if key.endswith(".parquet"):
                body = s3.get_object(Bucket=bucket, Key=key)["Body"].read()
                frames.append(pd.read_parquet(io.BytesIO(body)))

    if not frames:
        raise ValueError(f"No parquet files found at s3://{bucket}/{prefix}")

    return pd.concat(frames, ignore_index=True)


# ---------------------------------------------------------------------------
# Write helpers
# ---------------------------------------------------------------------------

def write_parquet_to_s3(df: pd.DataFrame, bucket: str, key: str) -> int:
    """Write a DataFrame as Snappy-compressed Parquet to S3. Returns file size in bytes."""
    buf = io.BytesIO()
    df.to_parquet(buf, index=False, compression="snappy", engine="pyarrow")
    buf.seek(0)
    data = buf.read()
    _put_object(bucket, key, data, content_type="application/octet-stream")
    return len(data)


def write_csv_to_s3(df: pd.DataFrame, bucket: str, key: str) -> int:
    """Write a DataFrame as CSV to S3 (useful for debugging / audit exports)."""
    data = df.to_csv(index=False).encode("utf-8")
    _put_object(bucket, key, data, content_type="text/csv")
    return len(data)


# ---------------------------------------------------------------------------
# Internal
# ---------------------------------------------------------------------------

def _get_object(bucket: str, key: str) -> bytes:
    s3 = boto3.client("s3")
    response = s3.get_object(Bucket=bucket, Key=key)
    return response["Body"].read()


def _put_object(bucket: str, key: str, data: bytes, content_type: str) -> None:
    s3 = boto3.client("s3")
    s3.put_object(Bucket=bucket, Key=key, Body=data, ContentType=content_type)
