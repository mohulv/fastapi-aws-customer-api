# ============================================================================
# Test Customer API Script
#
# This script automatically tests the deployed Customer API by:
# 1. Reading API credentials from Terraform outputs
# 2. Creating a test customer (POST request)
# 3. Retrieving the created customer (GET request)
# 4. Displaying the results
#
# Usage: .\test-api.ps1
# ============================================================================

param(
    [string]$Region = "us-east-1"  # AWS region (not currently used but kept for consistency)
)

Write-Host "Testing Customer API..." -ForegroundColor Cyan

# Get API URL and key from Terraform
Push-Location infra
try {
    $ApiUrl = terraform output -raw api_invoke_url 2>$null
    $ApiKey = terraform output -raw api_key_value 2>$null
    
    if ([string]::IsNullOrEmpty($ApiUrl) -or [string]::IsNullOrEmpty($ApiKey)) {
        Write-Host "Error: Could not get API URL or key from Terraform outputs." -ForegroundColor Red
        Write-Host "Make sure you're in the infra directory and Terraform has been applied." -ForegroundColor Red
        exit 1
    }
    
    Write-Host "API URL: $ApiUrl" -ForegroundColor Green
    Write-Host "API Key: $($ApiKey.Substring(0, [Math]::Min(10, $ApiKey.Length)))..." -ForegroundColor Green
    Write-Host ""
    
    # Test POST /customers
    Write-Host "Testing POST /customers..." -ForegroundColor Cyan
    $Body = @{
        name = "John Doe"
        email = "john.doe@example.com"
    } | ConvertTo-Json
    
    $Headers = @{
        "x-api-key" = $ApiKey
        "Content-Type" = "application/json"
    }
    
    try {
        $Response = Invoke-RestMethod -Uri "$ApiUrl/customers" -Method Post -Headers $Headers -Body $Body
        Write-Host "✓ POST successful" -ForegroundColor Green
        Write-Host "Response: $($Response | ConvertTo-Json)" -ForegroundColor Gray
        $CustomerId = $Response.customer_id
        Write-Host "Customer ID: $CustomerId" -ForegroundColor Yellow
        Write-Host ""
        
        # Test GET /customers/{id}
        if ($CustomerId) {
            Write-Host "Testing GET /customers/$CustomerId..." -ForegroundColor Cyan
            $GetHeaders = @{
                "x-api-key" = $ApiKey
            }
            
            try {
                $GetResponse = Invoke-RestMethod -Uri "$ApiUrl/customers/$CustomerId" -Method Get -Headers $GetHeaders
                Write-Host "✓ GET successful" -ForegroundColor Green
                Write-Host "Response: $($GetResponse | ConvertTo-Json)" -ForegroundColor Gray
            } catch {
                Write-Host "✗ GET failed" -ForegroundColor Red
                Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    } catch {
        Write-Host "✗ POST failed" -ForegroundColor Red
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    }
    
    Write-Host ""
    Write-Host "Done!" -ForegroundColor Green
} finally {
    Pop-Location
}

