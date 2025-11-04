# ============================================================================
# Terraform Infrastructure as Code for Customer API
#
# This configuration creates all AWS resources needed for the Customer API:
# - DynamoDB table for customer data storage
# - ECS Fargate cluster, task definition, and service
# - IAM roles and policies for ECS tasks
# - Security groups for network access
# - API Gateway REST API with API key authentication
# - CloudWatch Logs for application logging
#
# Resources are created in the region specified by var.region
# ============================================================================

# Terraform version and provider requirements
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"  # AWS provider version 5.x
    }
  }
}

# Configure AWS provider to use the specified region
# The region variable allows deployment to any AWS region
provider "aws" {
  region = var.region
}

# Backend base URL variable (defined here to be used in API Gateway integrations)
# This will be set to the ECS task's public IP after the service starts
variable "backend_base_url" {
  type        = string
  description = "Base URL for backend (e.g., http://PUBLIC_IP:8080)"
}

# -------------------------
# DynamoDB table
# -------------------------
resource "aws_dynamodb_table" "customers" {
  name         = var.table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "customer_id"

  attribute {
    name = "customer_id"
    type = "S"
  }

  tags = {
    Project   = var.project
    ManagedBy = "terraform"
  }
}

# -------------------------
# IAM role for ECS task (DDB + Logs)
# -------------------------
data "aws_iam_policy_document" "task_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "task_role" {
  name               = "${var.project}-task-role"
  assume_role_policy = data.aws_iam_policy_document.task_assume.json
  tags               = { Project = var.project }
}

data "aws_iam_policy_document" "task_inline" {
  statement {
    sid = "DynamoDBAccess"
    actions = [
      "dynamodb:PutItem",
      "dynamodb:GetItem",
      "dynamodb:DescribeTable"
    ]
    resources = [aws_dynamodb_table.customers.arn]
  }

  statement {
    sid = "LogsAccess"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "task_policy" {
  name   = "${var.project}-task-inline"
  role   = aws_iam_role.task_role.id
  policy = data.aws_iam_policy_document.task_inline.json
}

############################################
# Networking: use default VPC and subnets
############################################
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

############################################
# Security group for ECS task (open 8080 for demo)
############################################
resource "aws_security_group" "ecs_sg" {
  name   = "${var.project}-ecs-sg"
  vpc_id = data.aws_vpc.default.id

  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Project = var.project }
}

############################################
# CloudWatch logs for the container
############################################
resource "aws_cloudwatch_log_group" "ecs" {
  name              = "/ecs/${var.project}"
  retention_in_days = 7
  tags              = { Project = var.project }
}

############################################
# ECS cluster + task definition + service
############################################
resource "aws_ecs_cluster" "this" {
  name = "${var.project}-cluster"
  tags = { Project = var.project }
}

# Execution role (pull image from ECR + write logs)
data "aws_iam_policy_document" "exec_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "exec_role" {
  name               = "${var.project}-exec-role"
  assume_role_policy = data.aws_iam_policy_document.exec_assume.json
  tags               = { Project = var.project }
}

resource "aws_iam_role_policy_attachment" "exec_attach" {
  role       = aws_iam_role.exec_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_ecs_task_definition" "this" {
  family                   = "${var.project}-task"
  cpu                      = "256"
  memory                   = "512"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  execution_role_arn       = aws_iam_role.exec_role.arn
  task_role_arn            = aws_iam_role.task_role.arn

  container_definitions = jsonencode([
    {
      name      = "api"
      image     = var.image_uri
      essential = true
      portMappings = [
        { containerPort = 8080, hostPort = 8080, protocol = "tcp" }
      ]
      environment = [
        { name = "AWS_REGION", value = var.region },
        { name = "DDB_TABLE",  value = var.table_name }
      ]
      logConfiguration = {
        logDriver = "awslogs",
        options = {
          awslogs-group         = aws_cloudwatch_log_group.ecs.name,
          awslogs-region        = var.region,
          awslogs-stream-prefix = "ecs"
        }
      }
    }
  ])

  tags = { Project = var.project }
}

resource "aws_ecs_service" "this" {
  name            = "${var.project}-svc"
  cluster         = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.this.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = data.aws_subnets.default.ids
    assign_public_ip = true
    security_groups  = [aws_security_group.ecs_sg.id]
  }

  # IMPORTANT: No load_balancer block (no ALB in this workaround)
  tags = { Project = var.project }
}

############################################
# API Gateway (REST) → direct to ECS public IP
############################################
resource "aws_api_gateway_rest_api" "rest" {
  name = "${var.project}-rest"
}

# /customers
resource "aws_api_gateway_resource" "customers" {
  rest_api_id = aws_api_gateway_rest_api.rest.id
  parent_id   = aws_api_gateway_rest_api.rest.root_resource_id
  path_part   = "customers"
}

# POST /customers (requires API key)
resource "aws_api_gateway_method" "post_customer" {
  rest_api_id      = aws_api_gateway_rest_api.rest.id
  resource_id      = aws_api_gateway_resource.customers.id
  http_method      = "POST"
  authorization    = "NONE"
  api_key_required = true
}

resource "aws_api_gateway_integration" "post_customer" {
  rest_api_id             = aws_api_gateway_rest_api.rest.id
  resource_id             = aws_api_gateway_resource.customers.id
  http_method             = aws_api_gateway_method.post_customer.http_method
  type                    = "HTTP"
  integration_http_method = "POST"
  uri                     = "${var.backend_base_url}/customers"

  passthrough_behavior = "WHEN_NO_MATCH"
}

resource "aws_api_gateway_method_response" "post_customer_200" {
  rest_api_id = aws_api_gateway_rest_api.rest.id
  resource_id = aws_api_gateway_resource.customers.id
  http_method = aws_api_gateway_method.post_customer.http_method
  status_code = "200"
}

resource "aws_api_gateway_integration_response" "post_customer_200" {
  rest_api_id = aws_api_gateway_rest_api.rest.id
  resource_id = aws_api_gateway_resource.customers.id
  http_method = aws_api_gateway_method.post_customer.http_method
  status_code = aws_api_gateway_method_response.post_customer_200.status_code
}

# /customers/{id}
resource "aws_api_gateway_resource" "customer_id" {
  rest_api_id = aws_api_gateway_rest_api.rest.id
  parent_id   = aws_api_gateway_resource.customers.id
  path_part   = "{id}"
}

# GET /customers/{id} (requires API key)
resource "aws_api_gateway_method" "get_customer" {
  rest_api_id      = aws_api_gateway_rest_api.rest.id
  resource_id      = aws_api_gateway_resource.customer_id.id
  http_method      = "GET"
  authorization    = "NONE"
  api_key_required = true

  request_parameters = {
    "method.request.path.id" = true
  }
}

resource "aws_api_gateway_integration" "get_customer" {
  rest_api_id             = aws_api_gateway_rest_api.rest.id
  resource_id             = aws_api_gateway_resource.customer_id.id
  http_method             = aws_api_gateway_method.get_customer.http_method
  type                    = "HTTP"
  integration_http_method = "GET"
  uri                     = "${var.backend_base_url}/customers/{id}"

  request_parameters = {
    "integration.request.path.id" = "method.request.path.id"
  }

  passthrough_behavior = "WHEN_NO_MATCH"
}

resource "aws_api_gateway_method_response" "get_customer_200" {
  rest_api_id = aws_api_gateway_rest_api.rest.id
  resource_id = aws_api_gateway_resource.customer_id.id
  http_method = aws_api_gateway_method.get_customer.http_method
  status_code = "200"
}

resource "aws_api_gateway_integration_response" "get_customer_200" {
  rest_api_id = aws_api_gateway_rest_api.rest.id
  resource_id = aws_api_gateway_resource.customer_id.id
  http_method = aws_api_gateway_method.get_customer.http_method
  status_code = aws_api_gateway_method_response.get_customer_200.status_code
}

# Deploy (prod stage)
resource "aws_api_gateway_deployment" "deploy" {
  rest_api_id = aws_api_gateway_rest_api.rest.id

  depends_on = [
    aws_api_gateway_integration.post_customer,
    aws_api_gateway_integration.get_customer
  ]
}

resource "aws_api_gateway_stage" "prod" {
  rest_api_id   = aws_api_gateway_rest_api.rest.id
  deployment_id = aws_api_gateway_deployment.deploy.id
  stage_name    = "prod"
}

# API key + usage plan
resource "aws_api_gateway_api_key" "key" {
  name    = "${var.project}-key"
  enabled = true
}

resource "aws_api_gateway_usage_plan" "plan" {
  name = "${var.project}-plan"

  api_stages {
    api_id = aws_api_gateway_rest_api.rest.id
    stage  = aws_api_gateway_stage.prod.stage_name
  }
}

resource "aws_api_gateway_usage_plan_key" "plan_key" {
  key_id        = aws_api_gateway_api_key.key.id
  key_type      = "API_KEY"
  usage_plan_id = aws_api_gateway_usage_plan.plan.id
}
