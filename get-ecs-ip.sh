#!/bin/bash
# Script to get ECS task public IP and update Terraform configuration

set -e

REGION=${1:-us-east-1}
PROJECT=${2:-customer-api}
CLUSTER_NAME="${PROJECT}-cluster"
SERVICE_NAME="${PROJECT}-svc"

echo "Getting ECS task public IP for cluster: $CLUSTER_NAME, service: $SERVICE_NAME"

# Get task ARN
TASK_ARN=$(aws ecs list-tasks \
  --cluster "$CLUSTER_NAME" \
  --service-name "$SERVICE_NAME" \
  --region "$REGION" \
  --query 'taskArns[0]' \
  --output text)

if [ -z "$TASK_ARN" ] || [ "$TASK_ARN" == "None" ]; then
  echo "Error: No running tasks found. Make sure the ECS service is running."
  exit 1
fi

echo "Found task: $TASK_ARN"

# Get network interface ID
NETWORK_INTERFACE_ID=$(aws ecs describe-tasks \
  --cluster "$CLUSTER_NAME" \
  --tasks "$TASK_ARN" \
  --region "$REGION" \
  --query 'tasks[0].attachments[0].details[?name==`networkInterfaceId`].value' \
  --output text)

if [ -z "$NETWORK_INTERFACE_ID" ] || [ "$NETWORK_INTERFACE_ID" == "None" ]; then
  echo "Error: Could not find network interface ID"
  exit 1
fi

echo "Found network interface: $NETWORK_INTERFACE_ID"

# Get public IP
PUBLIC_IP=$(aws ec2 describe-network-interfaces \
  --network-interface-ids "$NETWORK_INTERFACE_ID" \
  --region "$REGION" \
  --query 'NetworkInterfaces[0].Association.PublicIp' \
  --output text)

if [ -z "$PUBLIC_IP" ] || [ "$PUBLIC_IP" == "None" ]; then
  echo "Error: Could not find public IP"
  exit 1
fi

echo ""
echo "=========================================="
echo "ECS Task Public IP: $PUBLIC_IP"
echo "Backend URL: http://$PUBLIC_IP:8080"
echo "=========================================="
echo ""

# Update tfvars file
TFVARS_FILE="infra/local.auto.tfvars"
if [ -f "$TFVARS_FILE" ]; then
  # Check if backend_base_url already exists
  if grep -q "backend_base_url" "$TFVARS_FILE"; then
    # Update existing line (Windows-compatible with sed)
    if [[ "$OSTYPE" == "msys" || "$OSTYPE" == "win32" ]]; then
      # Windows/PowerShell
      sed -i "s|backend_base_url = .*|backend_base_url = \"http://$PUBLIC_IP:8080\"|" "$TFVARS_FILE"
    else
      # Linux/Mac
      sed -i.bak "s|backend_base_url = .*|backend_base_url = \"http://$PUBLIC_IP:8080\"|" "$TFVARS_FILE"
      rm -f "${TFVARS_FILE}.bak"
    fi
    echo "Updated $TFVARS_FILE with new backend_base_url"
  else
    # Append new line
    echo "backend_base_url = \"http://$PUBLIC_IP:8080\"" >> "$TFVARS_FILE"
    echo "Added backend_base_url to $TFVARS_FILE"
  fi
else
  echo "Warning: $TFVARS_FILE not found. Creating it..."
  cat > "$TFVARS_FILE" << EOF
region           = "$REGION"
image_uri        = "REPLACE_WITH_YOUR_ECR_IMAGE_URI"
backend_base_url = "http://$PUBLIC_IP:8080"
EOF
  echo "Created $TFVARS_FILE. Don't forget to set image_uri!"
fi

echo ""
echo "Next steps:"
echo "1. Review the updated $TFVARS_FILE"
echo "2. Run: cd infra && terraform apply -auto-approve"
echo "3. Get your API key: terraform output -raw api_key_value"
echo "4. Test the API using the API Gateway URL from: terraform output api_invoke_url"


