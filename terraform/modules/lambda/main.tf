# ── Package Lambda code into ZIPs ─────────────────────────────────────────────
#
# Terraform zips the source directories at plan time.
# The shared/ utils are included in each function's package via the layer.
#
# NOTE: The pandas+pyarrow Lambda Layer must be built separately and uploaded
# to S3 before running terraform apply. See README for the build script.
# ─────────────────────────────────────────────────────────────────────────────

locals {
  lambda_src_root = "${path.root}/../lambda"
}

data "archive_file" "bronze" {
  type        = "zip"
  source_dir  = "${local.lambda_src_root}/bronze"
  output_path = "${path.module}/dist/bronze.zip"
}

data "archive_file" "silver" {
  type        = "zip"
  source_dir  = "${local.lambda_src_root}/silver"
  output_path = "${path.module}/dist/silver.zip"
}

data "archive_file" "gold" {
  type        = "zip"
  source_dir  = "${local.lambda_src_root}/gold"
  output_path = "${path.module}/dist/gold.zip"
}

data "archive_file" "shared" {
  type        = "zip"
  source_dir  = "${local.lambda_src_root}/shared"
  output_path = "${path.module}/dist/shared.zip"
}

# ── Lambda Layer (pandas + pyarrow + shared utils) ────────────────────────────
#
# Build the layer before apply:
#   cd lambda/shared
#   pip install -r requirements.txt -t layer/python --platform manylinux2014_x86_64 \
#       --python-version 3.12 --only-binary=:all:
#   cp *.py layer/python/
#   cd layer && zip -r ../layer.zip python/
#   aws s3 cp ../layer.zip s3://ans-health-pipeline-prod/lambda-layers/shared-layer.zip

data "aws_s3_object" "layer_zip" {
  bucket = var.bucket_name
  key    = "lambda-layers/shared-layer.zip"
}

resource "aws_lambda_layer_version" "shared" {
  layer_name          = "ans-pipeline-shared-${var.environment}"
  s3_bucket           = var.bucket_name
  s3_key              = "lambda-layers/shared-layer.zip"
  s3_object_version   = data.aws_s3_object.layer_zip.version_id
  compatible_runtimes = ["python3.12"]
  description         = "pandas 2.2.3, pyarrow 16.1.0, shared pipeline utilities"
}

# ── CloudWatch Log Groups (created before Lambdas to control retention) ───────

resource "aws_cloudwatch_log_group" "bronze" {
  name              = "/aws/lambda/ans-pipeline-bronze-${var.environment}"
  retention_in_days = 30
}

resource "aws_cloudwatch_log_group" "silver" {
  name              = "/aws/lambda/ans-pipeline-silver-${var.environment}"
  retention_in_days = 30
}

resource "aws_cloudwatch_log_group" "gold" {
  name              = "/aws/lambda/ans-pipeline-gold-${var.environment}"
  retention_in_days = 30
}

# ── Lambda: Bronze ────────────────────────────────────────────────────────────

resource "aws_lambda_function" "bronze" {
  function_name = "ans-pipeline-bronze-${var.environment}"
  role          = var.lambda_role_arn
  runtime       = "python3.12"
  handler       = "handler.handler"
  timeout       = 300
  memory_size   = 512

  filename         = data.archive_file.bronze.output_path
  source_code_hash = data.archive_file.bronze.output_base64sha256
  layers           = [aws_lambda_layer_version.shared.arn]

  environment {
    variables = {
      DATA_LAKE_BUCKET = var.bucket_name
      ENVIRONMENT      = var.environment
    }
  }

  depends_on = [aws_cloudwatch_log_group.bronze]
}

# ── Lambda: Silver ────────────────────────────────────────────────────────────

resource "aws_lambda_function" "silver" {
  function_name = "ans-pipeline-silver-${var.environment}"
  role          = var.lambda_role_arn
  runtime       = "python3.12"
  handler       = "handler.handler"
  timeout       = 300
  memory_size   = 1024  # pandas needs more memory

  filename         = data.archive_file.silver.output_path
  source_code_hash = data.archive_file.silver.output_base64sha256
  layers           = [aws_lambda_layer_version.shared.arn]

  environment {
    variables = {
      DATA_LAKE_BUCKET = var.bucket_name
      ENVIRONMENT      = var.environment
    }
  }

  depends_on = [aws_cloudwatch_log_group.silver]
}

# ── Lambda: Gold ──────────────────────────────────────────────────────────────

resource "aws_lambda_function" "gold" {
  function_name = "ans-pipeline-gold-${var.environment}"
  role          = var.lambda_role_arn
  runtime       = "python3.12"
  handler       = "handler.handler"
  timeout       = 300
  memory_size   = 1024

  filename         = data.archive_file.gold.output_path
  source_code_hash = data.archive_file.gold.output_base64sha256
  layers           = [aws_lambda_layer_version.shared.arn]

  environment {
    variables = {
      DATA_LAKE_BUCKET = var.bucket_name
      ENVIRONMENT      = var.environment
    }
  }

  depends_on = [aws_cloudwatch_log_group.gold]
}
