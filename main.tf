terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.1"
    }
  }
}

provider "aws" {
  region = "ap-northeast-3"
}

# 1. Generate a random suffix for unique naming
resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# 2. The S3 Bucket
resource "aws_s3_bucket" "promo_bucket" {
  bucket        = "black-friday-orders-${random_id.bucket_suffix.hex}"
  force_destroy = true
}

# 3. KMS Key for SNS Topic Encryption
resource "aws_kms_key" "sns_key" {
  description             = "KMS key for SNS topic encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM Root Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow SNS to use the key"
        Effect = "Allow"
        Principal = {
          Service = "sns.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      },
      {
        Sid    = "Allow S3 to use the key"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_kms_alias" "sns_key_alias" {
  name          = "alias/sns-topic-key"
  target_key_id = aws_kms_key.sns_key.key_id
}

data "aws_caller_identity" "current" {}

# 3. SNS Topic (the fan-out publisher of messages)
resource "aws_sns_topic" "orders_topic" {
  name              = "NewOrdersEvents"
  kms_master_key_id = aws_kms_key.sns_key.id # Enable KMS encryption for SNS topic
}

# 4. SQS Dead-Letter Queue
resource "aws_sqs_queue" "shipping_dlq" {
  name              = "ShippingQueueDLQ"
  kms_master_key_id = aws_kms_key.sns_key.id
}

# 5. SQS Queue (the queue that receives messages from the SNS topic)
resource "aws_sqs_queue" "shipping_queue" {
  name                      = "ShippingQueue"
  receive_wait_time_seconds = 10 # Enable long polling
  kms_master_key_id         = aws_kms_key.sns_key.id
  # The Redrive Policy connects the Main Queue to the DLQ
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.shipping_dlq.arn
    maxReceiveCount     = 3
  })
}
# 6. SNS Topic Subscription to SQS Queue
resource "aws_sns_topic_subscription" "order_updates_sqs_target" {
  topic_arn = aws_sns_topic.orders_topic.arn
  protocol  = "sqs"
  endpoint  = aws_sqs_queue.shipping_queue.arn
}
# 7. SQS Policy (Allow SNS to write to Queue)
resource "aws_sqs_queue_policy" "allow_sns_write" {
  queue_url = aws_sqs_queue.shipping_queue.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "${aws_sqs_queue.shipping_queue.arn}/SQSDefaultPolicy"
    Statement = [
      {
        Sid    = "Allow-SNS-SendMessage"
        Effect = "Allow"
        Principal = {
          AWS = "*"
        }
        Action   = "SQS:SendMessage"
        Resource = aws_sqs_queue.shipping_queue.arn
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = aws_sns_topic.orders_topic.arn
          }
        }
      }
    ]
  })
}

# 8. SNS Policy (Allow S3 to publish to SNS)
resource "aws_sns_topic_policy" "default_policy" {
  arn = aws_sns_topic.orders_topic.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "${aws_sns_topic.orders_topic.arn}/SNSDefaultPolicy"
    Statement = [
      {
        Sid    = "Allow-S3-Publish"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action   = "SNS:Publish"
        Resource = aws_sns_topic.orders_topic.arn
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.promo_bucket.arn
          }
        }
      }
    ]
  })
}

# 9. S3 Bucket Notification to SNS Topic
resource "aws_s3_bucket_notification" "s3_to_sns" {
  bucket = aws_s3_bucket.promo_bucket.id

  topic {
    topic_arn = aws_sns_topic.orders_topic.arn
    # Trigger notification for all object creation events (Put, Copy, Post)
    events = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_sns_topic_policy.default_policy]
}
