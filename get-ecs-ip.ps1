# ============================================================================
# Get ECS Task Public IP and Update Terraform Configuration
#
# This script:
# 1. Queries the running ECS task to get its network interface ID
# 2. Retrieves the public IP address from the network interface
# 3. Updates the Terraform variables file (local.auto.tfvars) with the new IP
#
# This is necessary because ECS tasks get new IPs when they restart, and
# API Gateway needs to know the current IP to route traffic to the backend.
# ============================================================================

param(
    [string]$Region = "us-east-1",  # AWS region where ECS is deployed
    [string]$Project = "customer-api"  # Project name (used to construct cluster/service names)
)

$ClusterName = "$Project-cluster"
$ServiceName = "$Project-svc"

Write-Host "Getting ECS task public IP for cluster: $ClusterName, service: $ServiceName" -ForegroundColor Cyan

# Get task ARN
$TaskArns = aws ecs list-tasks --cluster $ClusterName --service-name $ServiceName --region $Region --query 'taskArns[0]' --output text

if ([string]::IsNullOrEmpty($TaskArns) -or $TaskArns -eq "None") {
    Write-Host "Error: No running tasks found. Make sure the ECS service is running." -ForegroundColor Red
    exit 1
}

$TaskArn = $TaskArns.Split("`n")[0].Trim()
Write-Host "Found task: $TaskArn" -ForegroundColor Green

# Get network interface ID
$NetworkInterfaceId = aws ecs describe-tasks --cluster $ClusterName --tasks $TaskArn --region $Region --query 'tasks[0].attachments[0].details[?name==`networkInterfaceId`].value' --output text

if ([string]::IsNullOrEmpty($NetworkInterfaceId) -or $NetworkInterfaceId -eq "None") {
    Write-Host "Error: Could not find network interface ID" -ForegroundColor Red
    exit 1
}

Write-Host "Found network interface: $NetworkInterfaceId" -ForegroundColor Green

# Get public IP
$PublicIp = aws ec2 describe-network-interfaces --network-interface-ids $NetworkInterfaceId --region $Region --query 'NetworkInterfaces[0].Association.PublicIp' --output text

if ([string]::IsNullOrEmpty($PublicIp) -or $PublicIp -eq "None") {
    Write-Host "Error: Could not find public IP" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Yellow
Write-Host "ECS Task Public IP: $PublicIp" -ForegroundColor Green
Write-Host "Backend URL: http://$PublicIp:8080" -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Yellow
Write-Host ""

# Update tfvars file
$TfvarsFile = "infra\local.auto.tfvars"
if (Test-Path $TfvarsFile) {
    $Content = Get-Content $TfvarsFile -Raw
    
    if ($Content -match "backend_base_url") {
        $Content = $Content -replace "backend_base_url\s*=\s*.*", "backend_base_url = `"http://$PublicIp:8080`""
        Set-Content -Path $TfvarsFile -Value $Content -NoNewline
        Write-Host "Updated $TfvarsFile with new backend_base_url" -ForegroundColor Green
    } else {
        Add-Content -Path $TfvarsFile -Value "backend_base_url = `"http://$PublicIp:8080`""
        Write-Host "Added backend_base_url to $TfvarsFile" -ForegroundColor Green
    }
} else {
    Write-Host "Warning: $TfvarsFile not found. Creating it..." -ForegroundColor Yellow
    $Content = @"
region           = "$Region"
image_uri        = "REPLACE_WITH_YOUR_ECR_IMAGE_URI"
backend_base_url = "http://$PublicIp:8080"
"@
    Set-Content -Path $TfvarsFile -Value $Content
    Write-Host "Created $TfvarsFile. Don't forget to set image_uri!" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host "1. Review the updated $TfvarsFile"
Write-Host "2. Run: cd infra; terraform apply -auto-approve"
Write-Host "3. Get your API key: terraform output -raw api_key_value"
Write-Host "4. Test the API using the API Gateway URL from: terraform output api_invoke_url"

