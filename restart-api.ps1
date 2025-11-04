# ============================================================================
# Restart Customer API for Interview
#
# This script automates the process of restarting the Customer API after
# it has been stopped (scaled to 0). It:
# 1. Scales the ECS service back to 1 task
# 2. Waits for the task to start
# 3. Gets the new ECS task public IP (it changes on restart)
# 4. Updates API Gateway integration with the new IP
# 5. Creates a new deployment to activate changes
# 6. Displays the API credentials for testing
#
# Usage: .\restart-api.ps1
# ============================================================================

param(
    [string]$Region = "us-east-1",  # AWS region where infrastructure is deployed
    [string]$Project = "customer-api"  # Project name (used to construct resource names)
)

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Restarting Customer API for Interview" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Start ECS service
Write-Host "Step 1: Starting ECS service..." -ForegroundColor Yellow
$clusterName = "$Project-cluster"
$serviceName = "$Project-svc"

$service = aws ecs update-service --cluster $clusterName --service $serviceName --desired-count 1 --region $Region 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "Error starting ECS service" -ForegroundColor Red
    exit 1
}

Write-Host "✓ ECS service started" -ForegroundColor Green
Write-Host ""

# Wait for task to start
Write-Host "Step 2: Waiting for ECS task to start (30 seconds)..." -ForegroundColor Yellow
Start-Sleep -Seconds 30

# Check if task is running
$tasks = aws ecs list-tasks --cluster $clusterName --service-name $serviceName --region $Region --query 'taskArns[0]' --output text 2>&1
if ([string]::IsNullOrEmpty($tasks) -or $tasks -eq "None") {
    Write-Host "Warning: Task may not be running yet. Waiting additional 30 seconds..." -ForegroundColor Yellow
    Start-Sleep -Seconds 30
}

Write-Host "✓ Task should be running" -ForegroundColor Green
Write-Host ""

# Get task IP
Write-Host "Step 3: Getting ECS task IP..." -ForegroundColor Yellow
Push-Location $PSScriptRoot
try {
    .\get-ecs-ip.ps1 -Region $Region -Project $Project
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Error getting ECS IP. You may need to wait a bit longer." -ForegroundColor Red
        exit 1
    }
} finally {
    Pop-Location
}
Write-Host ""

# Update API Gateway
Write-Host "Step 4: Updating API Gateway..." -ForegroundColor Yellow
Push-Location "$PSScriptRoot\infra"
try {
    terraform apply -auto-approve 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Error updating API Gateway" -ForegroundColor Red
        exit 1
    }
    Write-Host "✓ API Gateway updated" -ForegroundColor Green
} finally {
    Pop-Location
}
Write-Host ""

# Create deployment to activate changes
Write-Host "Step 5: Creating API Gateway deployment..." -ForegroundColor Yellow
Push-Location "$PSScriptRoot\infra"
try {
    $apiUrl = terraform output -raw api_invoke_url 2>$null
    if ($apiUrl) {
        # Extract API ID from URL (format: https://API_ID.execute-api.region.amazonaws.com/stage)
        if ($apiUrl -match 'https://([^.]+)\.execute-api\.') {
            $apiId = $matches[1]
            aws apigateway create-deployment --rest-api-id $apiId --stage-name prod --region $Region 2>&1 | Out-Null
            Write-Host "✓ Deployment created" -ForegroundColor Green
        }
    }
} finally {
    Pop-Location
}
Write-Host ""

# Get credentials
Write-Host "==========================================" -ForegroundColor Green
Write-Host "API IS READY!" -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Green
Write-Host ""

Push-Location "$PSScriptRoot\infra"
try {
    Write-Host "API URL:" -ForegroundColor Cyan
    $apiUrl = terraform output -raw api_invoke_url
    Write-Host $apiUrl -ForegroundColor White
    Write-Host ""
    
    Write-Host "API Key:" -ForegroundColor Cyan
    $apiKey = terraform output -raw api_key_value
    Write-Host $apiKey -ForegroundColor White
    Write-Host ""
    
    Write-Host "You can now test the API in Postman!" -ForegroundColor Green
    Write-Host ""
    Write-Host "Example POST request:" -ForegroundColor Yellow
    Write-Host "  URL: $apiUrl/customers" -ForegroundColor Gray
    Write-Host "  Method: POST" -ForegroundColor Gray
    Write-Host "  Header: x-api-key = $apiKey" -ForegroundColor Gray
    Write-Host "  Header: Content-Type = application/json" -ForegroundColor Gray
    Write-Host "  Body: {`"name`":`"John Doe`",`"email`":`"john@example.com`"}" -ForegroundColor Gray
} finally {
    Pop-Location
}

