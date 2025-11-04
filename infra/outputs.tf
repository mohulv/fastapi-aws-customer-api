# ============================================================================
# Terraform Outputs
# 
# These outputs provide important information after deployment:
# - Run: terraform output                    # Show all outputs
# - Run: terraform output api_invoke_url     # Show specific output
# - Run: terraform output -raw api_key_value # Show raw value (no quotes)
# ============================================================================

# AWS region where resources are deployed
output "region" {
  value       = var.region
  description = "AWS region for the deployment"
}

# DynamoDB table name (useful for reference)
output "table_name" {
  value       = aws_dynamodb_table.customers.name
  description = "Name of the DynamoDB table"
}

# DynamoDB table ARN (useful for IAM policies or other resources)
output "table_arn" {
  value       = aws_dynamodb_table.customers.arn
  description = "ARN of the DynamoDB table"
}

# IAM task role name (for troubleshooting permissions)
output "task_role_name" {
  value       = aws_iam_role.task_role.name
  description = "Name of the IAM role used by ECS tasks"
}

# IAM task role ARN (for reference or cross-account access)
output "task_role_arn" {
  value       = aws_iam_role.task_role.arn
  description = "ARN of the IAM role used by ECS tasks"
}

# ECS cluster name (useful for AWS CLI commands)
output "ecs_cluster_name" {
  value       = aws_ecs_cluster.this.name
  description = "Name of the ECS cluster"
}

# ECS service name (useful for AWS CLI commands)
output "ecs_service_name" {
  value       = aws_ecs_service.this.name
  description = "Name of the ECS service"
}

# API Gateway invoke URL - this is the public endpoint for your API
# Use this URL in Postman or curl to test the API
output "api_invoke_url" {
  value       = "https://${aws_api_gateway_rest_api.rest.id}.execute-api.${var.region}.amazonaws.com/${aws_api_gateway_stage.prod.stage_name}"
  description = "Public URL for accessing the API via API Gateway"
}

# API key value - required in the x-api-key header for all requests
# Marked as sensitive so it won't be shown in terraform plan
output "api_key_value" {
  value       = aws_api_gateway_api_key.key.value
  description = "API key for authenticating requests (use in x-api-key header)"
  sensitive   = true
}

output "instructions" {
  value = <<-EOT
    Deployment Steps:
    1. After ECS service is running, get the task public IP:
       aws ecs list-tasks --cluster ${aws_ecs_cluster.this.name} --service-name ${aws_ecs_service.this.name} --region ${var.region}
       aws ecs describe-tasks --cluster ${aws_ecs_cluster.this.name} --tasks <TASK_ARN> --region ${var.region} --query 'tasks[0].attachments[0].details[?name==`networkInterfaceId`].value' --output text | xargs -I {} aws ec2 describe-network-interfaces --network-interface-ids {} --region ${var.region} --query 'NetworkInterfaces[0].Association.PublicIp' --output text
    
    2. Update infra/local.auto.tfvars with: backend_base_url = "http://<PUBLIC_IP>:8080"
    
    3. Run: terraform apply -auto-approve
    
    4. Use the API:
       curl -X POST https://${aws_api_gateway_rest_api.rest.id}.execute-api.${var.region}.amazonaws.com/${aws_api_gateway_stage.prod.stage_name}/customers \
         -H "x-api-key: $(terraform output -raw api_key_value)" \
         -H "Content-Type: application/json" \
         -d '{"name":"John Doe","email":"john@example.com"}'
  EOT
}