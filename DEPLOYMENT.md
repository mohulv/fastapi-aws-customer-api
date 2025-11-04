# FastAPI AWS Customer API - Deployment Guide

This project demonstrates a RESTful API built with FastAPI, deployed on AWS ECS, using DynamoDB for data storage, and API Gateway for external access.

## Architecture

- **FastAPI**: RESTful API with POST and GET endpoints
- **DynamoDB**: Customer data storage with customer_id as primary key
- **ECS Fargate**: Containerized application hosting
- **API Gateway**: External API access with API key authentication
- **Terraform**: Infrastructure as Code for all AWS resources

## Prerequisites

1. AWS CLI configured with appropriate credentials
2. Terraform >= 1.6.0 installed
3. Docker (for building and pushing images to ECR)
4. AWS account with permissions for:
   - ECS
   - DynamoDB
   - API Gateway
   - IAM
   - VPC (default VPC)
   - CloudWatch Logs

## Deployment Steps

### 1. Build and Push Docker Image to ECR

```bash
# Set your AWS account ID and region
export AWS_ACCOUNT_ID=621580824340  # Replace with your account ID
export AWS_REGION=us-east-1

# Login to ECR
aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com

# Create ECR repository (if not exists)
aws ecr create-repository --repository-name customer-api --region $AWS_REGION || true

# Build and tag image
docker build -t customer-api:latest .
docker tag customer-api:latest $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/customer-api:v2

# Push to ECR
docker push $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/customer-api:v2
```

### 2. Configure Terraform Variables

Edit `infra/local.auto.tfvars`:

```hcl
region           = "us-east-1"
image_uri        = "YOUR_ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/customer-api:v2"
backend_base_url = "http://127.0.0.1:8080"  # Temporary, will be updated after ECS deployment
```

### 3. Initial Terraform Apply (Creates ECS Service)

```bash
cd infra
terraform init
terraform plan
terraform apply
```

This will create:
- DynamoDB table
- ECS cluster and service
- IAM roles
- Security groups
- API Gateway (with temporary backend URL)

### 4. Get ECS Task Public IP and Update Configuration

**Option A: Using the helper script (Recommended)**

**Windows (PowerShell):**
```powershell
.\get-ecs-ip.ps1 -Region us-east-1 -Project customer-api
```

**Linux/Mac:**
```bash
chmod +x get-ecs-ip.sh
./get-ecs-ip.sh us-east-1 customer-api
```

**Option B: Manual steps**

```bash
# Get task ARN
TASK_ARN=$(aws ecs list-tasks --cluster customer-api-cluster --service-name customer-api-svc --region us-east-1 --query 'taskArns[0]' --output text)

# Get network interface ID
NETWORK_INTERFACE_ID=$(aws ecs describe-tasks --cluster customer-api-cluster --tasks $TASK_ARN --region us-east-1 --query 'tasks[0].attachments[0].details[?name==`networkInterfaceId`].value' --output text)

# Get public IP
PUBLIC_IP=$(aws ec2 describe-network-interfaces --network-interface-ids $NETWORK_INTERFACE_ID --region us-east-1 --query 'NetworkInterfaces[0].Association.PublicIp' --output text)

# Update infra/local.auto.tfvars with: backend_base_url = "http://$PUBLIC_IP:8080"
```

### 5. Update API Gateway with Correct Backend URL

```bash
cd infra
terraform apply  # This updates API Gateway with the correct backend URL
```

### 6. Get API Credentials

```bash
cd infra
terraform output api_invoke_url
terraform output -raw api_key_value
```

Save these values - you'll need them to test the API.

## Testing the API

### Option A: Using the test script

**Windows (PowerShell):**
```powershell
.\test-api.ps1 -Region us-east-1
```

**Linux/Mac:**
```bash
chmod +x test-api.sh
./test-api.sh us-east-1
```

### Option B: Using Postman or curl

**Create a Customer (POST):**
```bash
curl -X POST https://YOUR_API_GATEWAY_URL/prod/customers \
  -H "x-api-key: YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "name": "John Doe",
    "email": "john.doe@example.com"
  }'
```

**Get Customer (GET):**
```bash
curl -X GET https://YOUR_API_GATEWAY_URL/prod/customers/CUSTOMER_ID \
  -H "x-api-key: YOUR_API_KEY"
```

### Postman Configuration

1. Create a new request
2. Set method to POST or GET
3. Set URL to: `https://YOUR_API_GATEWAY_URL/prod/customers` (or `/customers/{id}` for GET)
4. Add header: `x-api-key: YOUR_API_KEY`
5. For POST, add header: `Content-Type: application/json`
6. For POST, add JSON body:
   ```json
   {
     "name": "John Doe",
     "email": "john.doe@example.com"
   }
   ```

## API Endpoints

### POST /customers
Creates a new customer with system-generated customer ID.

**Request:**
```json
{
  "name": "John Doe",
  "email": "john.doe@example.com"
}
```

**Response:**
```json
{
  "customer_id": "uuid-here"
}
```

### GET /customers/{customer_id}
Retrieves customer information by customer ID.

**Response:**
```json
{
  "customer_id": "uuid-here",
  "name": "John Doe",
  "email": "john.doe@example.com"
}
```

## Troubleshooting

### ECS Task Not Running
- Check CloudWatch Logs: `/ecs/customer-api`
- Verify security group allows inbound traffic on port 8080
- Check that the ECR image URI is correct
- Verify IAM roles have correct permissions

### API Gateway Returns 502/503
- Verify ECS task is running and healthy
- Check that `backend_base_url` in Terraform points to the correct ECS task IP
- Verify security group allows API Gateway to reach ECS task
- Test direct access to ECS task: `curl http://ECS_TASK_IP:8080/health`

### Cannot Access from Postman
- Verify API key is correct (check with `terraform output -raw api_key_value`)
- Ensure you're using HTTPS (API Gateway requires it)
- Check that the API Gateway stage is deployed (`terraform apply` may be needed)

### DynamoDB Errors
- Verify IAM task role has DynamoDB permissions
- Check that table name matches in `main.py` and Terraform
- Verify region is correct

## Cleanup

To destroy all resources:

```bash
cd infra
terraform destroy
```

**Note:** This will delete the DynamoDB table and all customer data.

## Important Notes

- The ECS task public IP changes when the task restarts. You'll need to update `backend_base_url` and re-run `terraform apply` if this happens.
- For production, consider using an Application Load Balancer (ALB) instead of direct IP access.
- API Gateway API keys are shown in plain text in Terraform outputs. Store securely.

## Project Structure

```
fastapi-aws/
├── main.py                 # FastAPI application
├── Dockerfile              # Container definition
├── requirements.txt        # Python dependencies
├── infra/
│   ├── main.tf            # Main Terraform configuration
│   ├── variables.tf       # Variable definitions
│   ├── outputs.tf         # Output values
│   └── local.auto.tfvars  # Local variable values
├── get-ecs-ip.sh          # Helper script (Linux/Mac)
├── get-ecs-ip.ps1         # Helper script (Windows)
├── test-api.sh            # Test script (Linux/Mac)
└── test-api.ps1           # Test script (Windows)
```


