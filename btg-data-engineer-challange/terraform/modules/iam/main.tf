# ── Lambda Execution Role ─────────────────────────────────────────────────────

resource "aws_iam_role" "lambda" {
  name = "ans-pipeline-lambda-role-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "lambda_s3" {
  name = "lambda-s3-access"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3DataLake"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket"
        ]
        Resource = [
          var.bucket_arn,
          "${var.bucket_arn}/*"
        ]
      },
      {
        Sid    = "SSMBaseline"
        Effect = "Allow"
        Action = [
          "ssm:GetParameter",
          "ssm:PutParameter"
        ]
        Resource = "arn:aws:ssm:${var.aws_region}:${var.account_id}:parameter/btg-pipeline/*"
      },
      {
        Sid    = "CloudWatchLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:${var.aws_region}:${var.account_id}:log-group:/aws/lambda/ans-pipeline-*:*"
      }
    ]
  })
}

# ── Step Functions Role ───────────────────────────────────────────────────────

resource "aws_iam_role" "sfn" {
  name = "ans-pipeline-sfn-role-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "states.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "sfn_lambda" {
  name = "sfn-invoke-lambda"
  role = aws_iam_role.sfn.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "InvokeLambda"
      Effect = "Allow"
      Action = ["lambda:InvokeFunction"]
      Resource = [
        "arn:aws:lambda:${var.aws_region}:${var.account_id}:function:ans-pipeline-bronze-${var.environment}",
        "arn:aws:lambda:${var.aws_region}:${var.account_id}:function:ans-pipeline-silver-${var.environment}",
        "arn:aws:lambda:${var.aws_region}:${var.account_id}:function:ans-pipeline-gold-${var.environment}"
      ]
    },
    {
      Sid    = "CloudWatchLogs"
      Effect = "Allow"
      Action = [
        "logs:CreateLogDelivery",
        "logs:GetLogDelivery",
        "logs:UpdateLogDelivery",
        "logs:DeleteLogDelivery",
        "logs:ListLogDeliveries",
        "logs:PutLogEvents",
        "logs:PutResourcePolicy",
        "logs:DescribeResourcePolicies",
        "logs:DescribeLogGroups"
      ]
      Resource = "*"
    }]
  })
}

# ── EventBridge Scheduler Role ────────────────────────────────────────────────

resource "aws_iam_role" "scheduler" {
  name = "ans-pipeline-scheduler-role-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "scheduler.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "scheduler_sfn" {
  name = "scheduler-start-sfn"
  role = aws_iam_role.scheduler.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "StartStateMachine"
      Effect = "Allow"
      Action = ["states:StartExecution"]
      Resource = "arn:aws:states:${var.aws_region}:${var.account_id}:stateMachine:ans-pipeline-${var.environment}"
    }]
  })
}

# ── Power BI / Athena Reader User ─────────────────────────────────────────────

resource "aws_iam_user" "powerbi" {
  name = "powerbi-athena-reader"
  path = "/pipeline/"
}

resource "aws_iam_access_key" "powerbi" {
  user = aws_iam_user.powerbi.name
}

resource "aws_iam_user_policy" "powerbi_athena" {
  name = "athena-read-only"
  user = aws_iam_user.powerbi.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AthenaQuery"
        Effect = "Allow"
        Action = [
          "athena:StartQueryExecution",
          "athena:GetQueryExecution",
          "athena:GetQueryResults",
          "athena:StopQueryExecution",
          "athena:ListQueryExecutions",
          "athena:GetWorkGroup"
        ]
        Resource = "arn:aws:athena:${var.aws_region}:${var.account_id}:workgroup/btg-pipeline"
      },
      {
        Sid    = "GlueCatalogRead"
        Effect = "Allow"
        Action = [
          "glue:GetDatabase",
          "glue:GetDatabases",
          "glue:GetTable",
          "glue:GetTables",
          "glue:GetPartition",
          "glue:GetPartitions",
          "glue:BatchGetPartition"
        ]
        Resource = [
          "arn:aws:glue:${var.aws_region}:${var.account_id}:catalog",
          "arn:aws:glue:${var.aws_region}:${var.account_id}:database/btg_pipeline",
          "arn:aws:glue:${var.aws_region}:${var.account_id}:table/btg_pipeline/*"
        ]
      },
      {
        Sid    = "S3AthenaResults"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:GetBucketLocation",
          "s3:ListBucket",
          "s3:ListBucketMultipartUploads",
          "s3:AbortMultipartUpload",
          "s3:CreateMultipartUpload",
          "s3:CompleteMultipartUpload",
          "s3:UploadPart"
        ]
        Resource = [
          "arn:aws:s3:::${var.bucket_arn_name}",
          "arn:aws:s3:::${var.bucket_arn_name}/*"
        ]
      }
    ]
  })
}
