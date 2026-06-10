variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "sa-east-1"
}

variable "environment" {
  description = "Deployment environment (prod, staging, dev)"
  type        = string
  default     = "prod"
}

variable "data_lake_bucket" {
  description = "S3 bucket name for the data lake (bronze/silver/gold layers)"
  type        = string
  default     = "ans-health-pipeline-prod"
}

variable "athena_results_bucket" {
  description = "S3 bucket for Athena query results"
  type        = string
  default     = "ans-health-pipeline-prod"
}

variable "pipeline_cron" {
  description = "Cron expression for the monthly EventBridge schedule (ANS publishes ~5th business day)"
  type        = string
  default     = "cron(0 8 10 * ? *)"  # 10th of every month at 08:00 UTC
}
