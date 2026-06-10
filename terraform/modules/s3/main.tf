# ── Data Lake Bucket ──────────────────────────────────────────────────────────

resource "aws_s3_bucket" "data_lake" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_versioning" "data_lake" {
  bucket = aws_s3_bucket.data_lake.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data_lake" {
  bucket = aws_s3_bucket.data_lake.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "data_lake" {
  bucket                  = aws_s3_bucket.data_lake.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Lifecycle: move Silver/Gold Parquet to IA after 90 days, expire Bronze CSV after 1 year
resource "aws_s3_bucket_lifecycle_configuration" "data_lake" {
  bucket = aws_s3_bucket.data_lake.id

  rule {
    id     = "bronze-expire"
    status = "Enabled"
    filter { prefix = "bronze/" }
    expiration { days = 365 }
  }

  rule {
    id     = "silver-transition"
    status = "Enabled"
    filter { prefix = "silver/" }
    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }
  }

  rule {
    id     = "gold-transition"
    status = "Enabled"
    filter { prefix = "gold/" }
    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }
  }

  rule {
    id     = "athena-results-expire"
    status = "Enabled"
    filter { prefix = "athena-results/" }
    expiration { days = 30 }
  }
}

# ── Terraform State Bucket (bootstrap — only needed once) ─────────────────────
# Uncomment on first apply to create the state backend bucket.
# After creating, move state to remote backend and comment this out.

# resource "aws_s3_bucket" "tf_state" {
#   bucket = "btg-pipeline-terraform-state"
# }
#
# resource "aws_s3_bucket_versioning" "tf_state" {
#   bucket = aws_s3_bucket.tf_state.id
#   versioning_configuration { status = "Enabled" }
# }
#
# resource "aws_s3_bucket_server_side_encryption_configuration" "tf_state" {
#   bucket = aws_s3_bucket.tf_state.id
#   rule {
#     apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
#   }
# }
#
# resource "aws_dynamodb_table" "tf_lock" {
#   name         = "btg-pipeline-terraform-lock"
#   billing_mode = "PAY_PER_REQUEST"
#   hash_key     = "LockID"
#   attribute {
#     name = "LockID"
#     type = "S"
#   }
# }
