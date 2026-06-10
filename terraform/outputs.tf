output "data_lake_bucket" {
  description = "S3 data lake bucket name"
  value       = module.s3.bucket_name
}

output "bronze_lambda_arn" {
  description = "Bronze Lambda function ARN"
  value       = module.lambda.bronze_arn
}

output "silver_lambda_arn" {
  description = "Silver Lambda function ARN"
  value       = module.lambda.silver_arn
}

output "gold_lambda_arn" {
  description = "Gold Lambda function ARN"
  value       = module.lambda.gold_arn
}

output "state_machine_arn" {
  description = "Step Functions state machine ARN"
  value       = module.step_functions.state_machine_arn
}

output "powerbi_user_access_key" {
  description = "Access key ID for the powerbi-athena-reader IAM user"
  value       = module.iam.powerbi_access_key_id
  sensitive   = true
}

output "powerbi_user_secret_key" {
  description = "Secret access key for the powerbi-athena-reader IAM user (shown once)"
  value       = module.iam.powerbi_secret_access_key
  sensitive   = true
}
