output "lambda_role_arn" {
  value = aws_iam_role.lambda.arn
}

output "sfn_role_arn" {
  value = aws_iam_role.sfn.arn
}

output "scheduler_role_arn" {
  value = aws_iam_role.scheduler.arn
}

output "powerbi_access_key_id" {
  value     = aws_iam_access_key.powerbi.id
  sensitive = true
}

output "powerbi_secret_access_key" {
  value     = aws_iam_access_key.powerbi.secret
  sensitive = true
}
