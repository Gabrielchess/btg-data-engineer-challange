# ── EventBridge Scheduler – monthly pipeline trigger ─────────────────────────

resource "aws_scheduler_schedule" "monthly_pipeline" {
  name        = "ans-pipeline-monthly-${var.environment}"
  description = "Triggers the ANS health pipeline on the 10th of every month at 08:00 UTC"
  group_name  = "default"

  schedule_expression          = var.cron_expression
  schedule_expression_timezone = "America/Sao_Paulo"

  flexible_time_window {
    mode                      = "FLEXIBLE"
    maximum_window_in_minutes = 60  # allow up to 1h window to avoid cold-start spikes
  }

  target {
    arn      = var.state_machine_arn
    role_arn = var.scheduler_role_arn

    input = jsonencode({
      source      = "eventbridge-scheduler"
      environment = var.environment
    })

    retry_policy {
      maximum_event_age_in_seconds = 3600
      maximum_retry_attempts       = 2
    }
  }

  state = "ENABLED"
}
