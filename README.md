# Customer Management API - AWS Deployment

A RESTful API built with FastAPI, deployed on AWS ECS, using DynamoDB for data storage, and API Gateway for external access. All infrastructure is managed with Terraform.

## 📋 Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Features](#features)
- [Project Structure](#project-structure)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Deployment Guide](#deployment-guide)
- [API Documentation](#api-documentation)
- [Cost Management](#cost-management)
- [Troubleshooting](#troubleshooting)

## 🎯 Overview

This project demonstrates a production-ready RESTful API with:
- **FastAPI** for the API framework
- **DynamoDB** for NoSQL data storage
- **ECS Fargate** for containerized hosting
- **API Gateway** for external API access with authentication
- **Terraform** for Infrastructure as Code (IaC)

The API allows you to create customers with system-generated IDs and retrieve customer information by ID.

## 🏗️ Architecture

```
┌─────────────┐
│   Client    │ (Postman, curl, etc.)
│  (Internet) │
└──────┬──────┘
       │ HTTPS + API Key
       ▼
┌─────────────────┐
│  API Gateway    │ (REST API with API Key Auth)
│  (Public)       │
└──────┬──────────┘
       │ HTTP
       ▼
┌─────────────────┐
│  ECS Fargate    │ (FastAPI Container)
│  (Private VPC)  │
└──────┬──────────┘
       │
       ▼
┌─────────────────┐
│  DynamoDB       │ (Customer Data)
│  (NoSQL)        │
└─────────────────┘
```

### Components

1. **API Gateway**: Public-facing REST API endpoint with API key authentication
2. **ECS Fargate**: Runs the FastAPI container in a serverless, scalable environment
3. **DynamoDB**: Stores customer data with `customer_id` as the primary key
4. **IAM Roles**: Provide permissions for ECS tasks to access DynamoDB and CloudWatch
5. **Security Groups**: Control network access to ECS tasks
6. **CloudWatch Logs**: Centralized logging for the application

## ✨ Features

- ✅ RESTful API with POST and GET endpoints
- ✅ System-generated unique customer IDs (UUID)
- ✅ API key authentication via API Gateway
- ✅ Infrastructure as Code with Terraform
- ✅ Multi-region deployment support
- ✅ Scalable serverless architecture (Fargate)
- ✅ Pay-per-request DynamoDB (cost-effective)
- ✅ Health check endpoint for monitoring

## 📁 Project Structure

```
fastapi-aws/
├── main.py                    # FastAPI application code
├── Dockerfile                 # Container definition
├── requirements.txt          # Python dependencies
├── README.md                  # This file
├── DEPLOYMENT.md             # Detailed deployment instructions
├── QUICK_START.md            # Quick reference guide
├── STOP_START_INSTRUCTIONS.md # How to stop/start infrastructure
│
├── infra/                    # Terraform infrastructure code
│   ├── main.tf              # Main Terraform configuration
│   ├── variables.tf         # Variable definitions
│   ├── outputs.tf           # Output values
│   └── local.auto.tfvars    # Local variable values
│
└── scripts/                  # Helper scripts
    ├── get-ecs-ip.ps1       # Get ECS task IP (Windows)
    ├── get-ecs-ip.sh        # Get ECS task IP (Linux/Mac)
    ├── test-api.ps1         # Test API (Windows)
    ├── test-api.sh          # Test API (Linux/Mac)
    └── restart-api.ps1      # Restart infrastructure
```

## 🔧 Prerequisites

Before deploying, ensure you have:

1. **AWS Account** with appropriate permissions:
   - ECS (create clusters, services, task definitions)
   - DynamoDB (create tables)
   - API Gateway (create REST APIs)
   - IAM (create roles and policies)
   - VPC (use default VPC)
   - CloudWatch Logs (create log groups)
   - ECR (push Docker images)

2. **AWS CLI** installed and configured:
   ```bash
   aws --version
   aws configure
   ```

3. **Terraform** >= 1.6.0 installed:
   ```bash
   terraform version
   ```

4. **Docker** installed and running:
   ```bash
   docker --version
   ```

5. **Python 3.11+** (for local development/testing)

## 🚀 Quick Start

### 1. Clone and Navigate to Project
```bash
cd fastapi-aws
```

### 2. Build and Push Docker Image
```powershell
# Login to ECR
$AWS_ACCOUNT_ID = "YOUR_ACCOUNT_ID"
$REGION = "us-east-1"
aws ecr get-login-password --region $REGION | docker login --username AWS --password-stdin $AWS_ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com

# Build image
docker build -t customer-api:latest .

# Tag and push
docker tag customer-api:latest $AWS_ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com/customer-api:v2
docker push $AWS_ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com/customer-api:v2
```

### 3. Configure Terraform Variables
Edit `infra/local.auto.tfvars`:
```hcl
region           = "us-east-1"
image_uri        = "YOUR_ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/customer-api:v2"
backend_base_url = "http://127.0.0.1:8080"  # Temporary, updated after ECS starts
```

### 4. Deploy Infrastructure
```powershell
cd infra
terraform init
terraform apply
```

### 5. Get ECS Task IP and Update API Gateway
```powershell
cd ..
.\get-ecs-ip.ps1
cd infra
terraform apply
```

### 6. Get API Credentials
```powershell
terraform output api_invoke_url
terraform output -raw api_key_value
```

### 7. Test the API
See [API Documentation](#api-documentation) below.

## 📚 Deployment Guide

For detailed deployment instructions, see [DEPLOYMENT.md](DEPLOYMENT.md).

### Key Steps:
1. Build and push Docker image to ECR
2. Configure Terraform variables
3. Deploy infrastructure (`terraform apply`)
4. Get ECS task public IP
5. Update API Gateway with task IP
6. Test the API

## 📖 API Documentation

### Base URL
```
https://YOUR_API_ID.execute-api.us-east-1.amazonaws.com/prod
```

### Authentication
All requests require an API key in the header:
```
x-api-key: YOUR_API_KEY
```

### Endpoints

#### 1. Create Customer (POST)
**Endpoint:** `POST /customers`

**Headers:**
- `x-api-key`: Your API key
- `Content-Type`: application/json

**Request Body:**
```json
{
  "name": "John Doe",
  "email": "john.doe@example.com"
}
```

**Response:**
```json
{
  "customer_id": "550e8400-e29b-41d4-a716-446655440000"
}
```

**cURL Example:**
```bash
curl -X POST https://YOUR_API_ID.execute-api.us-east-1.amazonaws.com/prod/customers \
  -H "x-api-key: YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"name":"John Doe","email":"john@example.com"}'
```

#### 2. Get Customer (GET)
**Endpoint:** `GET /customers/{customer_id}`

**Headers:**
- `x-api-key`: Your API key

**Response:**
```json
{
  "customer_id": "550e8400-e29b-41d4-a716-446655440000",
  "name": "John Doe",
  "email": "john.doe@example.com"
}
```

**cURL Example:**
```bash
curl -X GET https://YOUR_API_ID.execute-api.us-east-1.amazonaws.com/prod/customers/CUSTOMER_ID \
  -H "x-api-key: YOUR_API_KEY"
```

#### 3. Health Check (GET)
**Endpoint:** `GET /health`

**Response:**
```json
{
  "status": "healthy"
}
```

### Postman Setup

1. Create a new request
2. Set method (POST or GET)
3. Enter URL: `https://YOUR_API_ID.execute-api.us-east-1.amazonaws.com/prod/customers`
4. Add header: `x-api-key: YOUR_API_KEY`
5. For POST: Add header `Content-Type: application/json` and JSON body
6. Click Send

## 💰 Cost Management

### Stop Infrastructure (Save Costs)

To stop the running container (main cost):
```powershell
aws ecs update-service --cluster customer-api-cluster --service customer-api-svc --desired-count 0 --region us-east-1
```

### Restart Infrastructure

Use the restart script:
```powershell
.\restart-api.ps1
```

### Cost Breakdown

**When Running:**
- ECS Fargate: ~$0.04/hour (256 CPU, 512 MB RAM)
- DynamoDB: Pay per request (~$0.25 per million requests)
- API Gateway: Pay per request (~$3.50 per million requests)
- CloudWatch Logs: ~$0.50 per GB ingested

**When Stopped (desired_count = 0):**
- ECS Fargate: $0 (no tasks running)
- DynamoDB: Minimal storage cost
- API Gateway: No cost (no requests)
- **Estimated monthly cost when stopped: < $1/month**

See [STOP_START_INSTRUCTIONS.md](STOP_START_INSTRUCTIONS.md) for detailed instructions.

## 🔍 Troubleshooting

### API Returns 502/503 Errors
- Check ECS task is running: `aws ecs list-tasks --cluster customer-api-cluster`
- Verify backend_base_url is correct in `infra/local.auto.tfvars`
- Check security group allows traffic on port 8080
- Test direct access: `curl http://ECS_TASK_IP:8080/health`

### "Missing Authentication Token" Error
- Ensure you're using the API Gateway URL (not ECS IP directly)
- Check `x-api-key` header is included
- Verify API key is correct: `terraform output -raw api_key_value`

### DynamoDB Errors
- Verify IAM task role has DynamoDB permissions
- Check table name matches: `terraform output table_name`
- Verify region is correct

### ECS Task Not Starting
- Check CloudWatch Logs: `/ecs/customer-api`
- Verify ECR image URI is correct and accessible
- Check IAM execution role has ECR permissions

### Can't Access from Postman
- Use HTTPS (not HTTP) for API Gateway URL
- Ensure API key header is set correctly
- Check API Gateway stage is deployed

## 🌍 Multi-Region Deployment

To deploy to a different AWS region:

1. **Push image to new region's ECR:**
   ```powershell
   aws ecr get-login-password --region us-west-2 | docker login ...
   docker push ACCOUNT_ID.dkr.ecr.us-west-2.amazonaws.com/customer-api:v2
   ```

2. **Create region-specific tfvars:**
   ```hcl
   # infra/us-west-2.auto.tfvars
   region = "us-west-2"
   image_uri = "ACCOUNT_ID.dkr.ecr.us-west-2.amazonaws.com/customer-api:v2"
   ```

3. **Deploy:**
   ```powershell
   terraform apply -var-file="us-west-2.auto.tfvars"
   ```

## 📝 Code Documentation

### main.py
- FastAPI application with customer management endpoints
- Uses Pydantic models for request/response validation
- Connects to DynamoDB using boto3
- Environment variables for configuration

### infra/main.tf
- Terraform configuration for all AWS resources
- DynamoDB table with customer_id as primary key
- ECS Fargate cluster and service
- API Gateway REST API with API key authentication
- IAM roles and security groups

### Dockerfile
- Multi-stage build for optimized image size
- Runs as non-root user for security
- Exposes port 8080 for FastAPI

## 🤝 Contributing

This is a demonstration project. For improvements:
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

## 📄 License

This project is provided as-is for demonstration purposes.

## 🙏 Acknowledgments

- FastAPI for the excellent web framework
- AWS for cloud infrastructure
- Terraform for Infrastructure as Code
- The open-source community

---

**Built with ❤️ for AWS Cloud demonstrations**

For interview/demo purposes, this project showcases:
- RESTful API design
- AWS cloud services integration
- Infrastructure as Code
- Containerization
- API security best practices


