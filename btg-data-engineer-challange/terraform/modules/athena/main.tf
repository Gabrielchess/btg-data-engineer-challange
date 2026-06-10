# ── Glue Data Catalog Database ────────────────────────────────────────────────

resource "aws_glue_catalog_database" "pipeline" {
  name        = "btg_pipeline"
  description = "ANS health beneficiary data — Bronze/Silver/Gold layers"
}

# ── Athena Workgroup ──────────────────────────────────────────────────────────

resource "aws_athena_workgroup" "pipeline" {
  name        = "btg-pipeline"
  description = "Workgroup for ANS pipeline analytical queries"
  state       = "ENABLED"

  configuration {
    enforce_workgroup_configuration    = true
    publish_cloudwatch_metrics_enabled = true

    result_configuration {
      output_location = "s3://${var.athena_results_bucket}/athena-results/"

      encryption_configuration {
        encryption_option = "SSE_S3"
      }
    }

    bytes_scanned_cutoff_per_query = 1073741824  # 1 GB safety limit per query
  }
}

# ── SSM Parameter – Silver row count baseline (managed by Lambda at runtime) ──
# Created with value 0. Lambda overwrites it after each Silver run.

resource "aws_ssm_parameter" "silver_baseline" {
  name        = "/btg-pipeline/silver/row_count/202508"
  description = "Silver layer row count baseline for delta DQ check (managed by Lambda)"
  type        = "String"
  value       = "0"

  lifecycle {
    # Lambda writes this value at runtime — don't let Terraform overwrite it on every plan
    ignore_changes = [value]
  }
}
