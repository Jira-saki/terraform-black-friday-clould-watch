resource "aws_cloudwatch_metric_alarm" "queue_depth_alarm" {
  alarm_name          = "ShippingQueue-HighDepth"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "ApproximateNumberOfMessagesVisible"
  namespace           = "AWS/SQS"
  period              = 60
  statistic           = "Average"
  threshold           = 50
  alarm_description   = "Alarm when queue depth exceeds 50 messages"
  
  dimensions = {
    QueueName = aws_sqs_queue.shipping_queue.name
  }
}

resource "aws_cloudwatch_metric_alarm" "dlq_alarm" {
  alarm_name          = "ShippingDLQ-NotEmpty"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "ApproximateNumberOfMessagesVisible"
  namespace           = "AWS/SQS"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  alarm_description   = "Alarm when DLQ has messages (Process Failed)"
  
  dimensions = {
    QueueName = aws_sqs_queue.shipping_dlq.name
  }
}