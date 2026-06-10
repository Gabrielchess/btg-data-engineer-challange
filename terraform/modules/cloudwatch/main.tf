# ── Observability Dashboard ───────────────────────────────────────────────────

resource "aws_cloudwatch_dashboard" "pipeline" {
  dashboard_name = "btg-pipeline-observability-${var.environment}"

  dashboard_body = jsonencode({
    widgets = [
      # Widget 1 – Full execution trace (all 3 layers)
      {
        type   = "log"
        x      = 0; y = 0; width = 24; height = 6
        properties = {
          title   = "Pipeline Execution Trace"
          region  = var.aws_region
          view    = "table"
          logGroupNames = [
            "/aws/lambda/ans-pipeline-bronze-${var.environment}",
            "/aws/lambda/ans-pipeline-silver-${var.environment}",
            "/aws/lambda/ans-pipeline-gold-${var.environment}"
          ]
          query = <<-EOT
            fields @timestamp, layer, stage, msg, elapsed
            | filter ispresent(layer)
            | sort @timestamp asc
          EOT
        }
      },
      # Widget 2 – DQ check results only
      {
        type   = "log"
        x      = 0; y = 6; width = 12; height = 6
        properties = {
          title   = "Data Quality Results"
          region  = var.aws_region
          view    = "table"
          logGroupNames = [
            "/aws/lambda/ans-pipeline-silver-${var.environment}",
            "/aws/lambda/ans-pipeline-gold-${var.environment}"
          ]
          query = <<-EOT
            fields @timestamp, layer, msg, level
            | filter msg like /DQ/
            | sort @timestamp asc
          EOT
        }
      },
      # Widget 3 – Volume metrics
      {
        type   = "log"
        x      = 12; y = 6; width = 12; height = 6
        properties = {
          title   = "Volume Metrics"
          region  = var.aws_region
          view    = "table"
          logGroupNames = [
            "/aws/lambda/ans-pipeline-bronze-${var.environment}",
            "/aws/lambda/ans-pipeline-silver-${var.environment}",
            "/aws/lambda/ans-pipeline-gold-${var.environment}"
          ]
          query = <<-EOT
            fields @timestamp, layer, metric_name, metric_value
            | filter ispresent(metric_name)
            | sort @timestamp asc
          EOT
        }
      },
      # Widget 4 – Warnings and errors
      {
        type   = "log"
        x      = 0; y = 12; width = 24; height = 6
        properties = {
          title   = "Warnings & Errors"
          region  = var.aws_region
          view    = "table"
          logGroupNames = [
            "/aws/lambda/ans-pipeline-bronze-${var.environment}",
            "/aws/lambda/ans-pipeline-silver-${var.environment}",
            "/aws/lambda/ans-pipeline-gold-${var.environment}"
          ]
          query = <<-EOT
            fields @timestamp, layer, level, msg
            | filter level in ["WARNING", "ERROR", "CRITICAL"]
            | sort @timestamp desc
          EOT
        }
      }
    ]
  })
}

# ── CloudWatch Alarms ─────────────────────────────────────────────────────────

resource "aws_cloudwatch_metric_alarm" "bronze_errors" {
  alarm_name          = "ans-pipeline-bronze-errors-${var.environment}"
  alarm_description   = "Bronze Lambda had errors in the last execution"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 0
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = "ans-pipeline-bronze-${var.environment}"
  }
}

resource "aws_cloudwatch_metric_alarm" "silver_errors" {
  alarm_name          = "ans-pipeline-silver-errors-${var.environment}"
  alarm_description   = "Silver Lambda had errors in the last execution"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 0
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = "ans-pipeline-silver-${var.environment}"
  }
}

resource "aws_cloudwatch_metric_alarm" "gold_errors" {
  alarm_name          = "ans-pipeline-gold-errors-${var.environment}"
  alarm_description   = "Gold Lambda had errors in the last execution"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 0
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = "ans-pipeline-gold-${var.environment}"
  }
}
