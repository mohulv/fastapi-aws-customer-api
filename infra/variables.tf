# ============================================================================
# Terraform Variables
# 
# These variables allow you to customize the deployment without modifying
# the main Terraform configuration. They can be set via:
# - .tfvars files (recommended)
# - Command line: terraform apply -var="region=us-west-2"
# - Environment variables: TF_VAR_region=us-west-2
# ============================================================================

# AWS region where all resources will be deployed
# Can be changed to deploy to any AWS region (us-west-2, eu-west-1, etc.)
variable "region" {
  type        = string
  default     = "us-east-1"
  description = "AWS region for resource deployment"
}

# Project name used as a prefix for all resource names
# Helps identify resources belonging to this project
variable "project" {
  type        = string
  default     = "customer-api"
  description = "Project name used for resource naming"
}

# DynamoDB table name
# This table stores customer data with customer_id as the primary key
variable "table_name" {
  type        = string
  default     = "Customers"
  description = "Name of the DynamoDB table for customer data"
}

# ECR image URI for the Docker container
# Format: <ACCOUNT_ID>.dkr.ecr.<REGION>.amazonaws.com/<REPO>:<TAG>
# This image must be built and pushed to ECR before deployment
variable "image_uri" {
  type        = string
  description = "ECR image URI for the FastAPI container (e.g., 123456789.dkr.ecr.us-east-1.amazonaws.com/customer-api:v2)"
}

# Backend base URL for API Gateway integration
# This is the public IP and port of the ECS task (e.g., http://54.123.45.67:8080)
# Must be updated after ECS service starts to get the task's public IP
variable "backend_base_url" {
  type        = string
  description = "Base URL of the ECS task (e.g., http://PUBLIC_IP:8080)"
}

