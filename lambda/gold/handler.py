"""
lambda/gold/handler.py
-----------------------
Gold layer: read Silver Parquet → aggregate → write 3 Gold Parquet datasets.

Aggregations use SUM(QT_BENEFICIARIO_ATIVO) — the real beneficiary count per row.

Input event (from Step Functions, output of Silver Lambda):
    {
        "silver_prefix":       "silver/ans/COMPETENCIA=202508/",
        "competencia":         "202508",
        "row_count":           79982,
        "total_beneficiarios": 350000
    }

Output:
    {
        "gold_tables": ["operadoras", "faixa_etaria", "municipios"],
        "competencia": "202508"
    }
"""

from __future__ import annotations

import os

import pandas as pd

from shared.data_quality import DQ
from shared.logger import PipelineLogger
from shared.s3_io import read_parquet_from_s3, write_parquet_to_s3

BUCKET = os.environ["DATA_LAKE_BUCKET"]


def handler(event: dict, context) -> dict:
    log = PipelineLogger(layer="gold", run_id=getattr(context, "aws_request_id", None))
    silver_prefix = event["silver_prefix"]
    competencia   = event["competencia"]

    # ── 1. Read Silver ───────────────────────────────────────────────────────
    with log.stage("read_silver", prefix=silver_prefix):
        df = read_parquet_from_s3(BUCKET, silver_prefix)
        log.metric("silver_rows_read", len(df))
        log.metric("total_beneficiarios_ativos", int(df["QT_BENEFICIARIO_ATIVO"].sum()))

    # Quick DQ on the incoming Silver
    with log.stage("input_dq"):
        (
            DQ(df, log)
            .check("min_rows", n=100,                     critical=True)
            .check("not_null", col="QT_BENEFICIARIO_ATIVO", critical=True)
            .check("non_negative", col="QT_BENEFICIARIO_ATIVO", critical=False)
            .run()
        )

    # ── 2. Build aggregations ────────────────────────────────────────────────

    results = {}

    with log.stage("agg_operadoras"):
        df_op = (
            df.groupby(["CD_OPERADORA", "NM_RAZAO_SOCIAL", "MODALIDADE_OPERADORA"],
                       dropna=False)
              .agg(
                  TOTAL_BENEFICIARIOS_ATIVOS     = ("QT_BENEFICIARIO_ATIVO",     "sum"),
                  TOTAL_BENEFICIARIOS_ADERIDOS   = ("QT_BENEFICIARIO_ADERIDO",   "sum"),
                  TOTAL_BENEFICIARIOS_CANCELADOS = ("QT_BENEFICIARIO_CANCELADO", "sum"),
                  QT_MUNICIPIOS                  = ("CD_MUNICIPIO",              "nunique"),
              )
              .reset_index()
              .sort_values("TOTAL_BENEFICIARIOS_ATIVOS", ascending=False)
              .assign(RANK=lambda d: range(1, len(d) + 1),
                      COMPETENCIA=competencia)
        )
        key = f"gold/ans/operadoras/COMPETENCIA={competencia}/data.parquet"
        write_parquet_to_s3(df_op, BUCKET, key)
        log.metric("gold_operadoras_rows", len(df_op))
        results["operadoras"] = key

    with log.stage("agg_faixa_etaria"):
        df_fe = (
            df.groupby(["DE_FAIXA_ETARIA"], dropna=False)
              .agg(
                  TOTAL_BENEFICIARIOS_ATIVOS     = ("QT_BENEFICIARIO_ATIVO",     "sum"),
                  TOTAL_BENEFICIARIOS_ADERIDOS   = ("QT_BENEFICIARIO_ADERIDO",   "sum"),
                  TOTAL_BENEFICIARIOS_CANCELADOS = ("QT_BENEFICIARIO_CANCELADO", "sum"),
              )
              .reset_index()
              .sort_values("TOTAL_BENEFICIARIOS_ATIVOS", ascending=False)
              .assign(RANK=lambda d: range(1, len(d) + 1),
                      COMPETENCIA=competencia)
        )
        key = f"gold/ans/faixa_etaria/COMPETENCIA={competencia}/data.parquet"
        write_parquet_to_s3(df_fe, BUCKET, key)
        log.metric("gold_faixa_etaria_rows", len(df_fe))
        results["faixa_etaria"] = key

    with log.stage("agg_municipios"):
        df_mun = (
            df.groupby(["CD_MUNICIPIO", "NM_MUNICIPIO", "SG_UF"], dropna=False)
              .agg(
                  TOTAL_BENEFICIARIOS_ATIVOS     = ("QT_BENEFICIARIO_ATIVO",     "sum"),
                  TOTAL_BENEFICIARIOS_ADERIDOS   = ("QT_BENEFICIARIO_ADERIDO",   "sum"),
                  TOTAL_BENEFICIARIOS_CANCELADOS = ("QT_BENEFICIARIO_CANCELADO", "sum"),
                  QT_OPERADORAS                  = ("CD_OPERADORA",              "nunique"),
              )
              .reset_index()
              .sort_values("TOTAL_BENEFICIARIOS_ATIVOS", ascending=False)
              .assign(RANK=lambda d: range(1, len(d) + 1),
                      COMPETENCIA=competencia)
        )
        key = f"gold/ans/municipios/COMPETENCIA={competencia}/data.parquet"
        write_parquet_to_s3(df_mun, BUCKET, key)
        log.metric("gold_municipios_rows", len(df_mun))
        results["municipios"] = key

    log.info("Gold complete", tables=list(results.keys()), competencia=competencia)

    return {
        "gold_tables": list(results.keys()),
        "gold_keys":   results,
        "competencia": competencia,
    }
