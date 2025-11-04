# How to Stop and Start Your Customer API

## Current Status
- **API Gateway URL**: `https://ff58elxy0g.execute-api.us-east-1.amazonaws.com/prod`
- **API Key**: `al0WFm1g3R5phGgwT3aIZ4WuefKV0Vtu2HBx9Zkr`
- **Region**: `us-east-1`
- **Image URI**: `621580824340.dkr.ecr.us-east-1.amazonaws.com/customer-api:v2`

## ✅ Infrastructure is Currently STOPPED

The ECS service has been scaled to 0 tasks, which stops the running container (main cost). All other infrastructure (DynamoDB, API Gateway, IAM, etc.) remains but costs almost nothing when idle.

---

## 🚀 To Restart for Your Interview

### Option 1: Use the Restart Script (Easiest)

Simply run:
```powershell
.\restart-api.ps1
```

This will:
1. Start the ECS service (scale to 1 task)
2. Wait for the task to start
3. Get the new ECS task IP (it will be different)
4. Update API Gateway with the new IP
5. Create a new deployment
6. Show you the new API URL and key (they should be the same)

**Time**: ~2-3 minutes

### Option 2: Manual Steps

If you prefer to do it manually:

```powershell
# 1. Start ECS service
aws ecs update-service --cluster customer-api-cluster --service customer-api-svc --desired-count 1 --region us-east-1

# 2. Wait ~30 seconds for task to start
Start-Sleep -Seconds 30

# 3. Get ECS task IP
.\get-ecs-ip.ps1

# 4. Update API Gateway
cd infra
terraform apply -auto-approve

# 5. Create deployment
aws apigateway create-deployment --rest-api-id ff58elxy0g --stage-name prod --region us-east-1

# 6. Get credentials
terraform output api_invoke_url
terraform output -raw api_key_value
```

---

## 💰 Cost Notes

**When Stopped (Current State)**:
- ✅ ECS Fargate: $0 (no tasks running)
- ✅ DynamoDB: ~$0 (PAY_PER_REQUEST, only charged when used)
- ✅ API Gateway: ~$0 (only charged per request)
- ✅ CloudWatch Logs: Minimal storage cost

**When Running**:
- ECS Fargate: ~$0.04/hour per task (256 CPU, 512 MB RAM)
- DynamoDB: Pay per request (very cheap)
- API Gateway: Pay per request (very cheap)

**Estimated Monthly Cost When Stopped**: < $1/month
**Estimated Monthly Cost When Running 24/7**: ~$30/month

---

## 📝 Important Notes

1. **API Gateway URL and Key**: These should remain the same when you restart. The infrastructure is preserved, only the ECS task is stopped.

2. **ECS Task IP**: The ECS task will get a NEW public IP when it restarts. This is why we need to update API Gateway after restarting.

3. **DynamoDB Data**: Your customer data in DynamoDB is preserved when you stop/start.

4. **If API Gateway URL Changes**: If for some reason the API Gateway URL changes, you'll get a new one from `terraform output api_invoke_url`.

---

## 🆘 Troubleshooting

### If restart script fails:
1. Check AWS CLI is configured: `aws sts get-caller-identity`
2. Check ECS service status: `aws ecs describe-services --cluster customer-api-cluster --services customer-api-svc --region us-east-1`
3. Check CloudWatch logs if task fails: Look in `/ecs/customer-api` log group

### If API doesn't work after restart:
1. Verify ECS task is running: `aws ecs list-tasks --cluster customer-api-cluster --service-name customer-api-svc --region us-east-1`
2. Check the new IP was updated: Look at `infra/local.auto.tfvars` - should have `backend_base_url = "http://<NEW_IP>:8080"`
3. Verify API Gateway deployment was created
4. Test direct access to ECS: `curl http://<ECS_TASK_IP>:8080/health`

---

## 📅 For Your Interview

When you're ready for your interview:

1. **Run the restart script** (takes 2-3 minutes)
2. **Test in Postman** to make sure it works
3. **You're ready to demo!**

The API will be accessible from anywhere via the API Gateway URL with API key authentication.


