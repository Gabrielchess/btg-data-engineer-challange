-- =============================================================================
-- 02_bronze_table.sql
-- External table pointing to the raw CSV files uploaded by the Lambda function.
-- Replace ${BUCKET} with your actual S3 bucket name.
-- =============================================================================

CREATE EXTERNAL TABLE IF NOT EXISTS btg_pipeline.ans_beneficiarios_bronze (
    CD_OPERADORA              STRING,
    NM_RAZAO_SOCIAL           STRING,
    NR_CNPJ                   STRING,
    MODALIDADE_OPERADORA      STRING,
    SG_UF                     STRING,
    CD_MUNICIPIO              STRING,
    NM_MUNICIPIO              STRING,
    TP_SEXO                   STRING,
    DE_FAIXA_ETARIA           STRING,
    DE_FAIXA_ETARIA_REDU      STRING,
    CD_PLANO                  STRING,
    TP_VIGENCIA_PLANO         STRING,
    DE_CONTRATACAO            STRING,
    DE_SEGMENTACAO            STRING,
    DE_ABRANGENCIA_COBERT     STRING,
    QT_BENEFICIARIOS_ATIVOS   STRING,   -- raw string; casted in Silver
    QT_BENEFICIARIOS_ATIVO_HOSP  STRING,
    QT_BENEFICIARIOS_ATIVO_ODONT STRING,
    DT_CARGA                  STRING,
    COMPETENCIA               STRING
)
PARTITIONED BY (
    year  STRING,
    month STRING
)
ROW FORMAT SERDE 'org.apache.hadoop.hive.serde2.OpenCSVSerde'
WITH SERDEPROPERTIES (
    'separatorChar' = ';',
    'quoteChar'     = '"',
    'escapeChar'    = '\\'
)
STORED AS TEXTFILE
LOCATION 's3://${BUCKET}/bronze/ans/beneficiarios/'
TBLPROPERTIES (
    'skip.header.line.count' = '1',
    'classification'         = 'csv',
    'has_encrypted_data'     = 'false'
);

-- After creating the table, discover existing partitions:
MSCK REPAIR TABLE btg_pipeline.ans_beneficiarios_bronze;
