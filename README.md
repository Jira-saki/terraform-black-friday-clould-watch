# 🏯 The Terraformed Watchtower: Secure AWS Event-Driven Architecture

A robust, serverless fan-out architecture designed to handle high-throughput order processing (e.g., Black Friday traffic). This project uses **Terraform** to provision a secure, decoupled infrastructure on AWS, featuring end-to-end encryption and automated monitoring.

## 🏗️ Architecture Overview

The system follows the **Fan-out Pattern** to decouple the storage layer from the processing layer:

1. **Ingestion:** Files uploaded to a secure **S3 Bucket**.
2. **Event Notification:** S3 triggers an event notification to an **SNS Topic**.
3. **Fan-out:** SNS broadcoasts the message to an **SQS Queue**.
4. **Processing:** Consumers (Python/Lambda) poll the queue for reliable processing.
5. **Safety Net:** Failed messages are automatically routed to a **Dead Letter Queue (DLQ)**.

## 🔐 Key Features

* **Infrastructure as Code (IaC):** 100% defined in Terraform (HCL) for reproducible deployments.
* **Security First:**
  * **Server-Side Encryption:** Uses **AWS KMS (Customer Managed Keys)** to encrypt SNS topics and SQS queues.
  * **Least Privilege:** Granular IAM policies restrict access to specific resources (S3, SNS, SQS).
* **Resilience:** Implements **Dead Letter Queues (DLQ)** and Redrive Policies to handle message failures gracefully.
* **Observability:** Integrated **CloudWatch Alarms** for monitoring queue depth and DLQ errors ("The Watchtower").

## 🛠️ Technology Stack

* **Cloud Provider:** AWS (S3, SNS, SQS, KMS, CloudWatch)
* **IaC:** Terraform v1.x
* **Language:** HCL (HashiCorp Configuration Language)

## 📂 Project Structure

```text
.
├── main.tf         # Core infrastructure (S3, SNS, SQS, KMS, Policies)
├── provider.tf     # AWS Provider configuration
├── monitoring.tf   # CloudWatch Alarms (The Watchtower)
├── outputs.tf      # Deployment outputs (Bucket Name, Queue URL)
└── README.md       # Project documentation

