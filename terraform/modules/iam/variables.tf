variable "bucket_arn" {
  type = string
}

variable "bucket_arn_name" {
  description = "Bucket name extracted from ARN (for S3 resource statements)"
  type        = string
  default     = "ans-health-pipeline-prod"
}

variable "environment" {
  type = string
}

variable "aws_region" {
  type = string
}

variable "account_id" {
  type = string
}
