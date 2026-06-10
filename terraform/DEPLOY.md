# Terraform Deploy Guide

## Prerequisites

- [Terraform >= 1.6](https://developer.hashicorp.com/terraform/downloads)
- AWS CLI configured with credentials (`aws configure`)
- AWS account ID and region `sa-east-1`

---

## Step 1 – Bootstrap the remote state (first time only)

The Terraform state itself lives in S3. You need to create that bucket manually before running `terraform init`.

```bash
# Create the state bucket
aws s3api create-bucket \
  --bucket btg-pipeline-terraform-state \
  --region sa-east-1 \
  --create-bucket-configuration LocationConstraint=sa-east-1

# Enable versioning on it
aws s3api put-bucket-versioning \
  --bucket btg-pipeline-terraform-state \
  --versioning-configuration Status=Enabled

# Create the DynamoDB table for state locking
aws dynamodb create-table \
  --table-name btg-pipeline-terraform-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region sa-east-1
```

---

## Step 2 – Build the Lambda Layer

The pandas + pyarrow layer must be built for Linux (manylinux) and uploaded to S3 before `terraform apply`.

```bash
cd lambda/shared

# Install deps for Amazon Linux 2 (x86_64)
pip install -r requirements.txt \
  -t layer/python \
  --platform manylinux2014_x86_64 \
  --python-version 3.12 \
  --only-binary=:all:

# Copy shared utils into the layer
cp *.py layer/python/

# Zip it
cd layer && zip -r ../layer.zip python/

# Upload to S3
aws s3 cp ../layer.zip s3://ans-health-pipeline-prod/lambda-layers/shared-layer.zip \
  --region sa-east-1
```

---

## Step 3 – Init and apply

```bash
cd terraform

terraform init

terraform plan

terraform apply
```

---

## Step 4 – Run the DDL scripts in Athena

After `terraform apply`, create the external tables manually in the Athena console using the scripts in `sql/athena/ddl/` (01 → 04).

---

## Useful commands

```bash
# See outputs (Lambda ARNs, Power BI credentials)
terraform output

# Retrieve Power BI credentials (sensitive)
terraform output -raw powerbi_user_access_key
terraform output -raw powerbi_user_secret_key

# Destroy all resources
terraform destroy
```

---

## Module overview

| Module | Resources created |
|---|---|
| `s3` | Data lake bucket with versioning, encryption, lifecycle |
| `iam` | Lambda role, SFN role, EventBridge role, powerbi-athena-reader user |
| `lambda` | Layer + Bronze/Silver/Gold functions + Log Groups |
| `step_functions` | State machine + SNS alert topic |
| `eventbridge` | Monthly scheduler (cron: 10th of each month, 08:00 UTC) |
| `cloudwatch` | Dashboard + 3 Lambda error alarms |
| `athena` | Glue database + Athena workgroup + SSM baseline parameter |
