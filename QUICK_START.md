# Quick Start Guide

## For Your Interview Demo

### Step 1: Deploy Infrastructure
```bash
cd infra
terraform init
terraform apply -auto-approve
```

### Step 2: Get ECS Task IP (Windows)
```powershell
.\get-ecs-ip.ps1
```

### Step 3: Update API Gateway
```bash
cd infra
terraform apply -auto-approve
```

### Step 4: Get API Credentials
```bash
cd infra
terraform output api_invoke_url
terraform output -raw api_key_value
```

### Step 5: Test in Postman
- **URL**: Use the `api_invoke_url` from Step 4
- **Header**: `x-api-key: <api_key_value from Step 4>`
- **POST**: `/prod/customers` with body: `{"name":"John Doe","email":"john@example.com"}`
- **GET**: `/prod/customers/{customer_id}`

## What Was Fixed

✅ **main.py**: Now reads environment variables and works in AWS (removed local-only config)  
✅ **API Gateway**: Fixed integration to remove duplicate API key handling  
✅ **Helper Scripts**: Created scripts to get ECS IP and test the API  
✅ **Documentation**: Added comprehensive deployment guide

## Key Files Changed
- `main.py` - Now AWS-ready
- `infra/main.tf` - Fixed API Gateway integration
- `infra/outputs.tf` - Added helpful outputs
- New: `get-ecs-ip.ps1` / `get-ecs-ip.sh` - Auto-get ECS IP
- New: `test-api.ps1` / `test-api.sh` - Test API easily
- New: `DEPLOYMENT.md` - Full deployment instructions


