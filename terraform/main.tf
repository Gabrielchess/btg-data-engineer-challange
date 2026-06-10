terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }

  backend "s3" {
    bucket         = "btg-pipeline-terraform-state"
    key            = "ans-health-pipeline/terraform.tfstate"
    region         = "sa-east-1"
    encrypt        = true
    dynamodb_table = "btg-pipeline-terraform-lock"
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "btg-data-engineer-challenge"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

# ── Modules ──────────────────────────────────────────────────────────────────

module "s3" {
  source      = "./modules/s3"
  bucket_name = var.data_lake_bucket
  environment = var.environment
}

module "iam" {
  source      = "./modules/iam"
  bucket_arn  = module.s3.bucket_arn
  environment = var.environment
  aws_region  = var.aws_region
  account_id  = data.aws_caller_identity.current.account_id
}

module "lambda" {
  source               = "./modules/lambda"
  bucket_name          = var.data_lake_bucket
  lambda_role_arn      = module.iam.lambda_role_arn
  environment          = var.environment
  aws_region           = var.aws_region
  athena_results_bucket = var.athena_results_bucket

  depends_on = [module.s3, module.iam]
}

module "step_functions" {
  source              = "./modules/step_functions"
  bronze_lambda_arn   = module.lambda.bronze_arn
  silver_lambda_arn   = module.lambda.silver_arn
  gold_lambda_arn     = module.lambda.gold_arn
  sfn_role_arn        = module.iam.sfn_role_arn
  environment         = var.environment

  depends_on = [module.lambda]
}

module "eventbridge" {
  source          = "./modules/eventbridge"
  state_machine_arn = module.step_functions.state_machine_arn
  scheduler_role_arn = module.iam.scheduler_role_arn
  environment     = var.environment
  cron_expression = var.pipeline_cron

  depends_on = [module.step_functions]
}

module "cloudwatch" {
  source      = "./modules/cloudwatch"
  environment = var.environment
  aws_region  = var.aws_region
}

module "athena" {
  source                = "./modules/athena"
  data_lake_bucket      = var.data_lake_bucket
  athena_results_bucket = var.athena_results_bucket
  environment           = var.environment
}

# ── Data sources ─────────────────────────────────────────────────────────────

data "aws_caller_identity" "current" {}
