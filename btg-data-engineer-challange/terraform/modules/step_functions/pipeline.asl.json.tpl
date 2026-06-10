{
  "Comment": "ANS Beneficiarios pipeline – Bronze → Silver → Gold (Medallion)",
  "StartAt": "Bronze",
  "States": {

    "Bronze": {
      "Type": "Task",
      "Resource": "arn:aws:states:::lambda:invoke",
      "Parameters": {
        "FunctionName": "${BronzeLambdaArn}",
        "Payload.$": "$"
      },
      "ResultSelector": {
        "bronze_key.$":  "$.Payload.bronze_key",
        "competencia.$": "$.Payload.competencia",
        "row_count.$":   "$.Payload.row_count"
      },
      "Retry": [
        {
          "ErrorEquals": ["Lambda.ServiceException", "Lambda.TooManyRequestsException"],
          "IntervalSeconds": 10,
          "MaxAttempts": 3,
          "BackoffRate": 2
        }
      ],
      "Catch": [
        {
          "ErrorEquals": ["States.ALL"],
          "Next": "NotifyFailure",
          "ResultPath": "$.error"
        }
      ],
      "Next": "Silver"
    },

    "Silver": {
      "Type": "Task",
      "Resource": "arn:aws:states:::lambda:invoke",
      "Parameters": {
        "FunctionName": "${SilverLambdaArn}",
        "Payload.$": "$"
      },
      "ResultSelector": {
        "silver_prefix.$": "$.Payload.silver_prefix",
        "competencia.$":   "$.Payload.competencia",
        "row_count.$":     "$.Payload.row_count"
      },
      "Retry": [
        {
          "ErrorEquals": ["Lambda.ServiceException"],
          "IntervalSeconds": 10,
          "MaxAttempts": 2,
          "BackoffRate": 2
        }
      ],
      "Catch": [
        {
          "ErrorEquals": ["States.ALL"],
          "Next": "NotifyFailure",
          "ResultPath": "$.error"
        }
      ],
      "Next": "Gold"
    },

    "Gold": {
      "Type": "Task",
      "Resource": "arn:aws:states:::lambda:invoke",
      "Parameters": {
        "FunctionName": "${GoldLambdaArn}",
        "Payload.$": "$"
      },
      "ResultSelector": {
        "gold_tables.$": "$.Payload.gold_tables",
        "competencia.$": "$.Payload.competencia"
      },
      "Retry": [
        {
          "ErrorEquals": ["Lambda.ServiceException"],
          "IntervalSeconds": 10,
          "MaxAttempts": 2,
          "BackoffRate": 2
        }
      ],
      "Catch": [
        {
          "ErrorEquals": ["States.ALL"],
          "Next": "NotifyFailure",
          "ResultPath": "$.error"
        }
      ],
      "Next": "Success"
    },

    "Success": {
      "Type": "Succeed"
    },

    "NotifyFailure": {
      "Type": "Task",
      "Resource": "arn:aws:states:::sns:publish",
      "Parameters": {
        "TopicArn": "${AlertSnsTopicArn}",
        "Subject": "ANS Pipeline FAILED",
        "Message": {
          "Input.$": "States.JsonToString($)"
        }
      },
      "Next": "PipelineFailed"
    },

    "PipelineFailed": {
      "Type": "Fail",
      "Error": "PipelineError",
      "Cause": "One or more pipeline stages failed. Check SNS notification and CloudWatch logs."
    }

  }
}
