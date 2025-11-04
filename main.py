"""
FastAPI Customer Management API

This RESTful API provides endpoints to create and retrieve customer information.
It uses AWS DynamoDB for data storage and is designed to run on AWS ECS.

Endpoints:
- POST /customers: Create a new customer with auto-generated customer ID
- GET /customers/{customer_id}: Retrieve customer information by ID
- GET /health: Health check endpoint for monitoring
"""

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, EmailStr
import boto3
import uuid
import os

# ============================================================================
# Configuration: Read from environment variables
# These are set by Terraform when deploying to ECS
# ============================================================================
AWS_REGION = os.getenv("AWS_REGION", "us-east-1")  # AWS region for DynamoDB
DDB_TABLE = os.getenv("DDB_TABLE", "Customers")    # DynamoDB table name

# For local development: set DDB_ENDPOINT_URL to "http://localhost:8000" to use DynamoDB Local
# In AWS: leave as None to use real DynamoDB
DDB_ENDPOINT_URL = os.getenv("DDB_ENDPOINT_URL")  # None in AWS, set in local dev

# ============================================================================
# Pydantic Models: Define request/response data structures
# ============================================================================
class CustomerIn(BaseModel):
    """Input model for creating a customer - validates incoming POST requests"""
    name: str        # Customer's full name
    email: EmailStr # Customer's email (validated as proper email format)

class CustomerOut(BaseModel):
    """Output model for customer data - validates GET responses"""
    customer_id: str  # System-generated unique identifier
    name: str         # Customer's full name
    email: EmailStr  # Customer's email address

# ============================================================================
# DynamoDB Client Setup
# ============================================================================
# Build kwargs for boto3 DynamoDB client
dynamodb_kwargs = {"region_name": AWS_REGION}

# If endpoint URL is provided (local development), use it
if DDB_ENDPOINT_URL:
    dynamodb_kwargs["endpoint_url"] = DDB_ENDPOINT_URL

# Initialize DynamoDB resource and get reference to the table
dynamodb = boto3.resource("dynamodb", **dynamodb_kwargs)
table = dynamodb.Table(DDB_TABLE)

# ============================================================================
# FastAPI Application
# ============================================================================
app = FastAPI(title="Customer API", description="RESTful API for customer management")

# ============================================================================
# API Endpoints
# ============================================================================

@app.post("/customers", response_model=dict)
def create_customer(payload: CustomerIn):
    """
    Create a new customer with system-generated customer ID.
    
    This endpoint:
    1. Generates a unique UUID as the customer_id
    2. Stores the customer data in DynamoDB
    3. Returns the generated customer_id
    
    Args:
        payload: CustomerIn object containing name and email
        
    Returns:
        dict: {"customer_id": "uuid-string"}
        
    Raises:
        HTTPException: 500 if DynamoDB operation fails
    """
    # Generate a unique customer ID using UUID
    customer_id = str(uuid.uuid4())
    
    # Prepare the item to store in DynamoDB
    # customer_id is the primary key (hash key)
    item = {
        "customer_id": customer_id,
        "name": payload.name,
        "email": payload.email
    }
    
    try:
        # Store the customer in DynamoDB
        table.put_item(Item=item)
        
        # Return only the customer_id (as per requirements)
        return {"customer_id": customer_id}
    except Exception as e:
        # Handle any DynamoDB errors
        raise HTTPException(status_code=500, detail=f"Error creating customer: {str(e)}")


@app.get("/customers/{customer_id}", response_model=CustomerOut)
def get_customer(customer_id: str):
    """
    Retrieve customer information by customer ID.
    
    This endpoint:
    1. Queries DynamoDB using the customer_id as the primary key
    2. Returns the full customer record if found
    3. Returns 404 if customer doesn't exist
    
    Args:
        customer_id: The unique identifier for the customer
        
    Returns:
        CustomerOut: Customer object with customer_id, name, and email
        
    Raises:
        HTTPException: 404 if customer not found
        HTTPException: 500 if DynamoDB operation fails
    """
    try:
        # Query DynamoDB using customer_id as the key
        resp = table.get_item(Key={"customer_id": customer_id})
        
        # Extract the item from the response
        item = resp.get("Item")
        
        # Check if customer exists
        if not item:
            raise HTTPException(status_code=404, detail="Customer not found")
        
        # Return the customer data (automatically validated by CustomerOut model)
        return item
    except HTTPException:
        # Re-raise HTTP exceptions (like 404)
        raise
    except Exception as e:
        # Handle any other errors (DynamoDB issues, etc.)
        raise HTTPException(status_code=500, detail=f"Error retrieving customer: {str(e)}")


@app.get("/health")
def health_check():
    """
    Health check endpoint for monitoring and load balancer health checks.
    
    Returns:
        dict: {"status": "healthy"}
    """
    return {"status": "healthy"}