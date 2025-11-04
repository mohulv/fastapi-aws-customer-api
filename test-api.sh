#!/bin/bash
# Script to test the deployed API

set -e

REGION=${1:-us-east-1}

echo "Testing Customer API..."

# Get API URL and key from Terraform
cd infra || exit 1

API_URL=$(terraform output -raw api_invoke_url 2>/dev/null || echo "")
API_KEY=$(terraform output -raw api_key_value 2>/dev/null || echo "")

if [ -z "$API_URL" ] || [ -z "$API_KEY" ]; then
  echo "Error: Could not get API URL or key from Terraform outputs."
  echo "Make sure you're in the infra directory and Terraform has been applied."
  exit 1
fi

echo "API URL: $API_URL"
echo "API Key: ${API_KEY:0:10}..."
echo ""

# Test POST /customers
echo "Testing POST /customers..."
RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "$API_URL/customers" \
  -H "x-api-key: $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"name":"John Doe","email":"john.doe@example.com"}')

HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | sed '$d')

if [ "$HTTP_CODE" == "200" ]; then
  echo "✓ POST successful"
  echo "Response: $BODY"
  CUSTOMER_ID=$(echo "$BODY" | grep -o '"customer_id":"[^"]*"' | cut -d'"' -f4)
  echo "Customer ID: $CUSTOMER_ID"
  echo ""
  
  # Test GET /customers/{id}
  if [ -n "$CUSTOMER_ID" ]; then
    echo "Testing GET /customers/$CUSTOMER_ID..."
    GET_RESPONSE=$(curl -s -w "\n%{http_code}" -X GET "$API_URL/customers/$CUSTOMER_ID" \
      -H "x-api-key: $API_KEY")
    
    GET_HTTP_CODE=$(echo "$GET_RESPONSE" | tail -n1)
    GET_BODY=$(echo "$GET_RESPONSE" | sed '$d')
    
    if [ "$GET_HTTP_CODE" == "200" ]; then
      echo "✓ GET successful"
      echo "Response: $GET_BODY"
    else
      echo "✗ GET failed with HTTP $GET_HTTP_CODE"
      echo "Response: $GET_BODY"
    fi
  fi
else
  echo "✗ POST failed with HTTP $HTTP_CODE"
  echo "Response: $BODY"
fi

echo ""
echo "Done!"


