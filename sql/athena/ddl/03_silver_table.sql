-- =============================================================================
-- 03_silver_table.sql
-- External table over Silver Parquet files (btg_pipeline database).
-- Schema reflects the ANS Tocantins source with all corrections applied.
--
-- Inconsistências documentadas:
--   - CD_PLANO=-1 → sentinela ANS para registros sem código de plano definido
--   - CD_PLANO não é único globalmente (único apenas por operadora)
--   - DE_FAIXA_ETARIA_REAJ é necessária na PK (difere de DE_FAIXA_ETARIA)
-- =============================================================================

DROP TABLE IF EXISTS btg_pipeline.silver_beneficiarios;

CREATE EXTERNAL TABLE btg_pipeline.silver_beneficiarios (
    ID_CMPT_MOVEL               STRING,
    CD_OPERADORA                STRING,
    NM_RAZAO_SOCIAL             STRING,
    NR_CNPJ                     STRING,     -- masked: first 8 digits + XXXXXX
    MODALIDADE_OPERADORA        STRING,
    SG_UF                       STRING,
    CD_MUNICIPIO                STRING,
    NM_MUNICIPIO                STRING,
    TP_SEXO                     STRING,
    DE_FAIXA_ETARIA             STRING,
    DE_FAIXA_ETARIA_REAJ        STRING,     -- faixa usada para reajuste de preço (parte da PK)
    CD_PLANO                    STRING,
    TP_VIGENCIA_PLANO           STRING,
    DE_CONTRATACAO_PLANO        STRING,
    DE_SEGMENTACAO_PLANO        STRING,
    DE_ABRG_GEOGRAFICA_PLANO    STRING,
    COBERTURA_ASSIST_PLAN       STRING,
    TIPO_VINCULO                STRING,
    QT_BENEFICIARIO_ATIVO       BIGINT,
    QT_BENEFICIARIO_ADERIDO     BIGINT,
    QT_BENEFICIARIO_CANCELADO   BIGINT,
    DT_CARGA                    DATE,
    FL_PLANO_INDEFINIDO         BOOLEAN,    -- TRUE quando CD_PLANO=-1 (sentinela ANS)
    `_layer`                    STRING,
    `_run_id`                   STRING,
    `_ingested`                 STRING
)
PARTITIONED BY (COMPETENCIA STRING)
STORED AS PARQUET
LOCATION 's3://ans-health-pipeline-prod/silver/ans/'
TBLPROPERTIES ('parquet.compress'='SNAPPY');

-- Carrega partições automaticamente
MSCK REPAIR TABLE btg_pipeline.silver_beneficiarios;

-- Se MSCK não encontrar, adicionar manualmente:
-- ALTER TABLE btg_pipeline.silver_beneficiarios
-- ADD PARTITION (COMPETENCIA='202508')
-- LOCATION 's3://ans-health-pipeline-prod/silver/ans/COMPETENCIA=202508/';
