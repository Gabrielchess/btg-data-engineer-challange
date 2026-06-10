# ANS Health Pipeline

A data pipeline built for the BTG Data Engineer Challenge. The goal was to take raw ANS (Agência Nacional de Saúde Suplementar) beneficiary data from the state of Tocantins and turn it into something queryable, observable, and ready for analysis in Power BI.

The pipeline follows a Medallion Architecture (Bronze → Silver → Gold) and runs entirely on AWS, triggered monthly by EventBridge and orchestrated by Step Functions.

---

## What it does

Every month, the ANS publishes a new CSV file with health plan beneficiary data per municipality. This pipeline:

1. **Downloads** the file automatically from the ANS open data portal
2. **Cleans** it — fixes types, masks sensitive fields (CNPJ), removes duplicates
3. **Validates** the data quality with checks at each layer
4. **Aggregates** it into three analytical datasets
5. **Exposes** it via Athena SQL and Power BI

The whole pipeline runs in under 15 seconds.

---

## Architecture

```
EventBridge Scheduler (monthly cron)
        │
        ▼
  Step Functions ──────────────────────────────────────┐
  (Bronze → Silver → Gold)                      on failure
        │                                              │
        ├─► Lambda Bronze ──► S3 bronze/  (raw CSV)   ▼
        │                                         SNS Topic
        ├─► Lambda Silver ──► S3 silver/  (clean Parquet) ──► email alert
        │
        └─► Lambda Gold   ──► S3 gold/    (aggregated Parquet)
                                   │
                             Glue Data Catalog
                                   │
                                Athena
                                   │
                              Power BI (ODBC)
```

CloudWatch receives structured JSON logs from all three Lambdas. SSM Parameter Store keeps track of row counts between runs to detect anomalies. SNS fires an email alert if any stage fails.

---

## Tech Stack

| Purpose | Service |
|---|---|
| Scheduling | Amazon EventBridge Scheduler |
| Orchestration | AWS Step Functions |
| Compute | AWS Lambda (Python 3.12) |
| Storage | Amazon S3 |
| Dependencies | Lambda Layer (pandas 2.2.3 + pyarrow 16.1.0) |
| SQL catalog | AWS Glue Data Catalog + Amazon Athena |
| Monitoring | Amazon CloudWatch Logs |
| Alerts | Amazon SNS (email on pipeline failure) |
| Config | AWS SSM Parameter Store |
| Security | AWS IAM |
| Visualization | Power BI Desktop (Athena ODBC) |

---

## Project Structure

```
├── lambda/
│   ├── bronze/handler.py       # downloads ZIP from ANS, extracts CSV, uploads to S3
│   ├── silver/handler.py       # cleans, casts types, masks CNPJ, runs DQ checks
│   ├── gold/handler.py         # aggregates into 3 analytical datasets
│   └── shared/
│       ├── logger.py           # structured JSON logger with stage context manager
│       ├── data_quality.py     # fluent DQ framework (not_null, min_rows, row_delta...)
│       ├── s3_io.py            # S3 read/write helpers
│       └── requirements.txt    # Lambda Layer deps
├── sql/athena/
│   ├── ddl/                    # CREATE EXTERNAL TABLE scripts (01 → 04)
│   └── queries/                # q1, q2, q3 analytical queries
├── step-functions/
│   └── pipeline.asl.json       # state machine definition
├── architecture/
│   └── aws-architecture.drawio # full architecture diagram
└── tests/
    └── test_data_quality.py
```

---

## Data Quality findings

One of the more interesting parts of this project was figuring out the actual primary key of the source data. The ANS file isn't documented with a clear PK, so I had to find it empirically using pandas.

The minimal key that produces zero duplicates is:

```
CD_OPERADORA + CD_MUNICIPIO + TP_SEXO + DE_FAIXA_ETARIA +
DE_FAIXA_ETARIA_REAJ + CD_PLANO + TIPO_VINCULO +
DE_CONTRATACAO_PLANO + DE_SEGMENTACAO_PLANO + DE_ABRG_GEOGRAFICA_PLANO
```

A few things worth noting about the source data:

- **`DE_FAIXA_ETARIA_REAJ`** is a separate column from `DE_FAIXA_ETARIA` — it represents the pricing age band used for plan readjustment, not the registration age.
- **`CD_PLANO` is not globally unique** — the same plan codes appear across different operators. The real plan key is always `CD_OPERADORA + CD_PLANO`.
- **`CD_PLANO = -1`** is an ANS sentinel for records without a defined plan code. These are flagged with `FL_PLANO_INDEFINIDO = true` in the Silver layer and kept (not dropped).

The Silver layer runs 7 DQ checks per execution. Critical failures stop the pipeline before bad data reaches Gold.

---

## Query Results — Competência 2025-08

### Top 5 operators by active beneficiaries

| # | Operator | Type | Beneficiaries |
|---|---|---|---|
| 1 | Prevident Assistência Odontológica S.A | Odontologia de Grupo | 67,430 |
| 2 | Odontoprev S/A | Odontologia de Grupo | 52,832 |
| 3 | Unimed Palmas Cooperativa de Trabalho Médico | Cooperativa Médica | 29,356 |
| 4 | Bradesco Saúde S.A. | Seguradora Especializada em Saúde | 16,280 |
| 5 | Cooperativa de Trabalho Médico de Araguaína | Cooperativa Médica | 14,355 |

### Age group with most active beneficiaries

The **35 to 39 age group** leads with **27,447 beneficiaries**, followed closely by 40–44 (26,877) and 30–34 (25,337). The working-age population (25–54) accounts for the majority of active beneficiaries in Tocantins.

### Beneficiaries by municipality (Top 5)

| Municipality | Beneficiaries |
|---|---|
| Palmas | 127,812 |
| Araguaína | 37,846 |
| Gurupi | 18,251 |
| Porto Nacional | 15,821 |
| Paraíso do Tocantins | 7,542 |

Palmas, the state capital, has more than 3× the beneficiaries of Araguaína, the second largest city.

---

## Observability

Every stage of every Lambda emits structured JSON logs to CloudWatch:

```json
{
  "ts": "2026-06-10T13:47:00Z",
  "level": "INFO",
  "layer": "silver",
  "run_id": "9ad35c31-...",
  "elapsed": 5.97,
  "msg": "DQ PASS: no_duplicates"
}
```

The `btg-pipeline-observability` CloudWatch dashboard shows the full execution trace, DQ results, volume metrics and any warnings — all in one place using Log Insights queries.

---

## How to deploy

### Prerequisites
- AWS account with access to Lambda, S3, Athena, Step Functions, EventBridge, SSM, CloudWatch, IAM
- S3 bucket: `ans-health-pipeline-prod`
- Athena database: `btg_pipeline`

### Steps

1. Zip `lambda/shared/` with its dependencies and publish as a **Lambda Layer**
2. Deploy **Lambda Bronze**, **Silver**, and **Gold** — attach the layer to all three, set env var `DATA_LAKE_BUCKET=ans-health-pipeline-prod`
3. Create the **Step Functions** state machine from `step-functions/pipeline.asl.json` — replace the Lambda ARN placeholders
4. Run the DDL scripts in `sql/athena/ddl/` in order (01 → 04)
5. Create an **EventBridge** monthly schedule pointing to the state machine
6. Connect **Power BI** via Athena ODBC using the `powerbi-athena-reader` IAM user
