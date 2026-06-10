output "bronze_arn" {
  value = aws_lambda_function.bronze.arn
}

output "silver_arn" {
  value = aws_lambda_function.silver.arn
}

output "gold_arn" {
  value = aws_lambda_function.gold.arn
}

output "layer_arn" {
  value = aws_lambda_layer_version.shared.arn
}
