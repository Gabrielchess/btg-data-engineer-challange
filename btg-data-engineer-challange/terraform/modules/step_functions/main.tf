# ── CloudWatch Log Group for Step Functions ───────────────────────────────────

resource "aws_cloudwatch_log_group" "sfn" {
  name              = "/aws/states/ans-pipeline-${var.environment}"
  retention_in_days = 30
}

# ── State Machine ─────────────────────────────────────────────────────────────

resource "aws_sfn_state_machine" "pipeline" {
  name     = "ans-pipeline-${var.environment}"
  role_arn = var.sfn_role_arn
  type     = "STANDARD"

  # Injects real Lambda ARNs at deploy time using templatefile()
  definition = templatefile("${path.module}/pipeline.asl.json.tpl", {
    BronzeLambdaArn = var.bronze_lambda_arn
    SilverLambdaArn = var.silver_lambda_arn
    GoldLambdaArn   = var.gold_lambda_arn
    AlertSnsTopicArn = aws_sns_topic.pipeline_alerts.arn
  })

  logging_configuration {
    log_destination        = "${aws_cloudwatch_log_group.sfn.arn}:*"
    include_execution_data = true
    level                  = "ERROR"
  }

  tracing_configuration {
    enabled = true
  }
}

# ── SNS Topic for pipeline failure alerts ─────────────────────────────────────

resource "aws_sns_topic" "pipeline_alerts" {
  name = "ans-pipeline-alerts-${var.environment}"
}

# Add your email subscription here (optional):
# resource "aws_sns_topic_subscription" "email" {
#   topic_arn = aws_sns_topic.pipeline_alerts.arn
#   protocol  = "email"
#   endpoint  = "your-email@example.com"
# }
