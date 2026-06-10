"""
lambda/silver/handler.py
-------------------------
Silver layer: read raw Bronze CSV → clean → type-cast → mask → DQ → write Parquet.

Input event (from Step Functions, output of Bronze Lambda):
    {
        "bronze_key":  "bronze/ans/year=2025/month=08/beneficiarios.csv",
        "competencia": "202508",
        "row_count":   80000
    }

Output:
    {
        "silver_prefix": "silver/ans/COMPETENCIA=202508/",
        "competencia":   "202508",
        "row_count":     79982
    }

Source schema (ANS Tocantins):
    ID_CMPT_MOVEL, CD_OPERADORA, NM_RAZAO_SOCIAL, NR_CNPJ,
    MODALIDADE_OPERADORA, SG_UF, CD_MUNICIPIO, NM_MUNICIPIO,
    TP_SEXO, DE_FAIXA_ETARIA, DE_FAIXA_ETARIA_REAJ, CD_PLANO,
    TP_VIGENCIA_PLANO, DE_CONTRATACAO_PLANO, DE_SEGMENTACAO_PLANO,
    DE_ABRG_GEOGRAFICA_PLANO, COBERTURA_ASSIST_PLAN, TIPO_VINCULO,
    QT_BENEFICIARIO_ATIVO, QT_BENEFICIARIO_ADERIDO,
    QT_BENEFICIARIO_CANCELADO, DT_CARGA

PK mínima (descoberta por análise empírica):
    CD_OPERADORA + CD_MUNICIPIO + TP_SEXO + DE_FAIXA_ETARIA +
    DE_FAIXA_ETARIA_REAJ + CD_PLANO + TIPO_VINCULO +
    DE_CONTRATACAO_PLANO + DE_SEGMENTACAO_PLANO + DE_ABRG_GEOGRAFICA_PLANO

    Nota: as 3 últimas colunas são necessárias porque CD_PLANO=-1 (sentinela)
    aparece com contratos distintos para a mesma combinação de chaves anteriores.

Inconsistências identificadas na fonte:
    - CD_PLANO = -1 → sentinela para registros sem código de plano definido
    - CD_PLANO não é único globalmente → só é único dentro de uma operadora
      (ex: CD_PLANO='100' existe em 3 operadoras diferentes)
    - ID_CMPT_MOVEL é redundante (arquivo já é por competência)
"""

from __future__ import annotations

import os

import boto3
import pandas as pd

from shared.data_quality import DQ
from shared.logger import PipelineLogger
from shared.s3_io import read_csv_from_s3, write_parquet_to_s3

BUCKET = os.environ["DATA_LAKE_BUCKET"]

# All columns present in the ANS Tocantins CSV
RENAME = {
    "ID_CMPT_MOVEL":            "ID_CMPT_MOVEL",
    "CD_OPERADORA":             "CD_OPERADORA",
    "NM_RAZAO_SOCIAL":          "NM_RAZAO_SOCIAL",
    "NR_CNPJ":                  "NR_CNPJ",
    "MODALIDADE_OPERADORA":     "MODALIDADE_OPERADORA",
    "SG_UF":                    "SG_UF",
    "CD_MUNICIPIO":             "CD_MUNICIPIO",
    "NM_MUNICIPIO":             "NM_MUNICIPIO",
    "TP_SEXO":                  "TP_SEXO",
    "DE_FAIXA_ETARIA":          "DE_FAIXA_ETARIA",
    "DE_FAIXA_ETARIA_REAJ":     "DE_FAIXA_ETARIA_REAJ",   # ← faixa para reajuste de preço
    "CD_PLANO":                 "CD_PLANO",
    "TP_VIGENCIA_PLANO":        "TP_VIGENCIA_PLANO",
    "DE_CONTRATACAO_PLANO":     "DE_CONTRATACAO_PLANO",
    "DE_SEGMENTACAO_PLANO":     "DE_SEGMENTACAO_PLANO",
    "DE_ABRG_GEOGRAFICA_PLANO": "DE_ABRG_GEOGRAFICA_PLANO",
    "COBERTURA_ASSIST_PLAN":    "COBERTURA_ASSIST_PLAN",
    "TIPO_VINCULO":             "TIPO_VINCULO",
    "QT_BENEFICIARIO_ATIVO":    "QT_BENEFICIARIO_ATIVO",
    "QT_BENEFICIARIO_ADERIDO":  "QT_BENEFICIARIO_ADERIDO",
    "QT_BENEFICIARIO_CANCELADO":"QT_BENEFICIARIO_CANCELADO",
    "DT_CARGA":                 "DT_CARGA",
}

INT_COLS = [
    "QT_BENEFICIARIO_ATIVO",
    "QT_BENEFICIARIO_ADERIDO",
    "QT_BENEFICIARIO_CANCELADO",
]

# PK mínima descoberta por análise empírica do dataset
# CD_PLANO sozinho não é único globalmente — só dentro de uma operadora
# DE_CONTRATACAO_PLANO, DE_SEGMENTACAO_PLANO e DE_ABRG_GEOGRAFICA_PLANO são
# necessárias pois CD_PLANO=-1 (sentinela) aparece com contratos distintos
KEY_COLS = [
    "CD_OPERADORA", "CD_MUNICIPIO", "TP_SEXO",
    "DE_FAIXA_ETARIA", "DE_FAIXA_ETARIA_REAJ",
    "CD_PLANO", "TIPO_VINCULO",
    "DE_CONTRATACAO_PLANO",
    "DE_SEGMENTACAO_PLANO",
    "DE_ABRG_GEOGRAFICA_PLANO",
]


def handler(event: dict, context) -> dict:
    log = PipelineLogger(layer="silver", run_id=getattr(context, "aws_request_id", None))
    bronze_key  = event["bronze_key"]
    competencia = event["competencia"]

    # ── 1. Read Bronze CSV ───────────────────────────────────────────────────
    with log.stage("read_bronze", key=bronze_key):
        df = read_csv_from_s3(
            BUCKET, bronze_key,
            sep=";",
            encoding="utf-8",
            dtype=str,
        )
        log.metric("bronze_rows_read", len(df))
        log.info("Bronze columns found", columns=list(df.columns))

    # ── 2. Normalise column names ────────────────────────────────────────────
    with log.stage("normalise_columns"):
        df.columns = df.columns.str.strip().str.upper()
        available = [c for c in RENAME if c in df.columns]
        missing   = [c for c in RENAME if c not in df.columns]
        if missing:
            log.warning("Columns not found in source, skipping", missing=missing)
        df = df.rename(columns=RENAME)
        df = df[[RENAME[c] for c in available]]
        log.info("Columns selected", count=len(df.columns), cols=list(df.columns))

    # ── 3. Type casting ──────────────────────────────────────────────────────
    with log.stage("cast_types"):
        for col in INT_COLS:
            if col in df.columns:
                df[col] = (
                    df[col].str.strip()
                           .str.replace(r"\.", "", regex=True)
                           .str.replace(",", ".", regex=False)
                           .pipe(pd.to_numeric, errors="coerce")
                           .astype("Int64")
                )
                nulls = int(df[col].isna().sum())
                if nulls:
                    log.warning(f"Null values after cast in {col}", null_count=nulls)

        str_cols = [c for c in df.columns if c not in INT_COLS + ["DT_CARGA"]]
        for col in str_cols:
            df[col] = df[col].str.strip()

        if "DT_CARGA" in df.columns:
            df["DT_CARGA"] = pd.to_datetime(df["DT_CARGA"], errors="coerce").dt.date

    # ── 4. Mask sensitive fields ─────────────────────────────────────────────
    with log.stage("mask_cnpj"):
        if "NR_CNPJ" in df.columns:
            df["NR_CNPJ"] = df["NR_CNPJ"].apply(
                lambda v: v[:8] + "XXXXXX" if pd.notna(v) and len(str(v)) >= 8 else v
            )

    # ── 5. Flag source inconsistencies ──────────────────────────────────────
    with log.stage("flag_inconsistencies"):
        # CD_PLANO = -1 é sentinela da ANS para registros sem código de plano
        if "CD_PLANO" in df.columns:
            df["FL_PLANO_INDEFINIDO"] = df["CD_PLANO"].isin(["-1", "-1.0", ""])
            qt_indefinido = int(df["FL_PLANO_INDEFINIDO"].sum())
            if qt_indefinido:
                log.warning(
                    "Registros com CD_PLANO indefinido (-1)",
                    count=qt_indefinido,
                    note="CD_PLANO=-1 é sentinela ANS para plano sem código definido"
                )

        # CD_PLANO não é único globalmente — registra planos compartilhados entre operadoras
        if "CD_PLANO" in df.columns and "CD_OPERADORA" in df.columns:
            planos_multi_op = (
                df.groupby("CD_PLANO")["CD_OPERADORA"]
                  .nunique()
                  .pipe(lambda s: s[s > 1])
            )
            if not planos_multi_op.empty:
                log.warning(
                    "CD_PLANOs com múltiplas operadoras detectados",
                    count=len(planos_multi_op),
                    note="CD_PLANO não é globalmente único — chave real é CD_OPERADORA+CD_PLANO",
                    examples=planos_multi_op.head(5).to_dict(),
                )

    # ── 6. Deduplicate ───────────────────────────────────────────────────────
    with log.stage("deduplicate"):
        active_keys = [c for c in KEY_COLS if c in df.columns]
        before = len(df)
        df = df.drop_duplicates(subset=active_keys)
        dropped = before - len(df)
        log.info("Deduplication done", dropped=dropped, remaining=len(df),
                 key_cols=active_keys)
        if dropped > 0:
            log.warning("Linhas removidas na deduplicação", dropped=dropped)

    # ── 7. Add audit columns ─────────────────────────────────────────────────
    df["_layer"]    = "silver"
    df["_run_id"]   = getattr(context, "aws_request_id", "local")
    df["_ingested"] = pd.Timestamp.utcnow().isoformat()

    # ── 8. Data quality ──────────────────────────────────────────────────────
    with log.stage("data_quality"):
        baseline = int(_get_baseline(competencia))
        (
            DQ(df, log)
            .check("not_null",     col="CD_OPERADORA",          critical=True)
            .check("not_null",     col="NM_MUNICIPIO",          critical=True)
            .check("not_null",     col="QT_BENEFICIARIO_ATIVO", critical=True)
            .check("non_negative", col="QT_BENEFICIARIO_ATIVO", critical=False)
            .check("min_rows",     n=1_000,                     critical=True)
            .check("no_duplicates", cols=active_keys)
            .check("row_delta",    baseline=baseline,           max_drop_pct=20.0)
            .run()
        )

        total_beneficiarios = int(df["QT_BENEFICIARIO_ATIVO"].sum())
        log.metric("total_beneficiarios_ativos", total_beneficiarios)

    # ── 9. Write Silver Parquet ──────────────────────────────────────────────
    silver_key    = f"silver/ans/COMPETENCIA={competencia}/data.parquet"
    silver_prefix = f"silver/ans/COMPETENCIA={competencia}/"

    with log.stage("write_silver", key=silver_key):
        size = write_parquet_to_s3(df, BUCKET, silver_key)
        log.metric("silver_bytes_written", size)
        log.metric("silver_rows_written", len(df))

    _save_baseline(competencia, len(df))
    log.info("Silver complete", rows=len(df), prefix=silver_prefix,
             total_beneficiarios=total_beneficiarios)

    return {
        "silver_prefix":       silver_prefix,
        "competencia":         competencia,
        "row_count":           len(df),
        "total_beneficiarios": total_beneficiarios,
    }


# ── SSM helpers for row-count baseline ──────────────────────────────────────

def _ssm_param(competencia: str) -> str:
    return f"/btg-pipeline/silver/row_count/{competencia}"


def _get_baseline(competencia: str) -> int:
    try:
        ssm = boto3.client("ssm")
        return int(ssm.get_parameter(Name=_ssm_param(competencia))["Parameter"]["Value"])
    except Exception:
        return 0


def _save_baseline(competencia: str, count: int) -> None:
    try:
        ssm = boto3.client("ssm")
        ssm.put_parameter(Name=_ssm_param(competencia), Value=str(count),
                          Type="String", Overwrite=True)
    except Exception:
        pass
