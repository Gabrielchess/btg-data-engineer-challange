-- =============================================================================
-- 04_gold_tables.sql
-- Three Gold aggregated tables, optimised for analytical queries and Power BI.
-- =============================================================================

-- ─── Gold: Operadoras ────────────────────────────────────────────────────────
DROP TABLE IF EXISTS btg_pipeline.gold_operadoras;

CREATE EXTERNAL TABLE btg_pipeline.gold_operadoras (
    CD_OPERADORA                    STRING,
    NM_RAZAO_SOCIAL                 STRING,
    MODALIDADE_OPERADORA            STRING,
    TOTAL_BENEFICIARIOS_ATIVOS      BIGINT,
    TOTAL_BENEFICIARIOS_ADERIDOS    BIGINT,
    TOTAL_BENEFICIARIOS_CANCELADOS  BIGINT,
    QT_MUNICIPIOS                   BIGINT,
    RANK                            BIGINT
)
PARTITIONED BY (COMPETENCIA STRING)
STORED AS PARQUET
LOCATION 's3://ans-health-pipeline-prod/gold/ans/operadoras/'
TBLPROPERTIES ('parquet.compress'='SNAPPY');

MSCK REPAIR TABLE btg_pipeline.gold_operadoras;


-- ─── Gold: Faixa Etária ───────────────────────────────────────────────────────
DROP TABLE IF EXISTS btg_pipeline.gold_faixa_etaria;

CREATE EXTERNAL TABLE btg_pipeline.gold_faixa_etaria (
    DE_FAIXA_ETARIA                 STRING,
    TOTAL_BENEFICIARIOS_ATIVOS      BIGINT,
    TOTAL_BENEFICIARIOS_ADERIDOS    BIGINT,
    TOTAL_BENEFICIARIOS_CANCELADOS  BIGINT,
    RANK                            BIGINT
)
PARTITIONED BY (COMPETENCIA STRING)
STORED AS PARQUET
LOCATION 's3://ans-health-pipeline-prod/gold/ans/faixa_etaria/'
TBLPROPERTIES ('parquet.compress'='SNAPPY');

MSCK REPAIR TABLE btg_pipeline.gold_faixa_etaria;


-- ─── Gold: Municípios ─────────────────────────────────────────────────────────
DROP TABLE IF EXISTS btg_pipeline.gold_municipios;

CREATE EXTERNAL TABLE btg_pipeline.gold_municipios (
    CD_MUNICIPIO                    STRING,
    NM_MUNICIPIO                    STRING,
    SG_UF                           STRING,
    TOTAL_BENEFICIARIOS_ATIVOS      BIGINT,
    TOTAL_BENEFICIARIOS_ADERIDOS    BIGINT,
    TOTAL_BENEFICIARIOS_CANCELADOS  BIGINT,
    QT_OPERADORAS                   BIGINT,
    RANK                            BIGINT
)
PARTITIONED BY (COMPETENCIA STRING)
STORED AS PARQUET
LOCATION 's3://ans-health-pipeline-prod/gold/ans/municipios/'
TBLPROPERTIES ('parquet.compress'='SNAPPY');

MSCK REPAIR TABLE btg_pipeline.gold_municipios;
