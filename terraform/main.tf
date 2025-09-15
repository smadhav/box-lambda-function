# Terraform configuration for Box Lambda Function
terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Data sources
data "aws_caller_identity" "current" {}

# Variables
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "box_client_id" {
  description = "Box API Client ID"
  type        = string
  sensitive   = true
}

variable "box_client_secret" {
  description = "Box API Client Secret"
  type        = string
  sensitive   = true
}

# DynamoDB Table for storing access tokens
resource "aws_dynamodb_table" "tokens_table" {
  name           = "box-lambda-function-${var.environment}-tokens"
  billing_mode   = "PAY_PER_REQUEST"
  hash_key       = "folderId"

  attribute {
    name = "folderId"
    type = "S"
  }

  ttl {
    attribute_name = "ttl"
    enabled        = true
  }

  tags = {
    Name        = "Box Access Tokens Table"
    Environment = var.environment
  }
}

# Secrets Manager Secret for Box API credentials
resource "aws_secretsmanager_secret" "box_credentials" {
  name        = "box-lambda-function-${var.environment}-box-credentials"
  description = "Box API Client ID and Client Secret"

  tags = {
    Name        = "Box API Credentials"
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "box_credentials" {
  secret_id = aws_secretsmanager_secret.box_credentials.id
  secret_string = jsonencode({
    clientId       = var.box_client_id
    clientSecret   = var.box_client_secret
    boxSubjectType = var.box_subject_type
    boxSubjectId   = var.box_subject_id
  })
}

# IAM Role for Lambda function
resource "aws_iam_role" "lambda_role" {
  name = "box-lambda-function-${var.environment}-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "Box Lambda Role"
    Environment = var.environment
  }
}

# IAM Policy for Lambda function
resource "aws_iam_policy" "lambda_policy" {
  name        = "box-lambda-function-${var.environment}-policy"
  description = "Policy for Box Lambda function"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      },
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = aws_secretsmanager_secret.box_credentials.arn
      },
      {
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:GetItem",
          "dynamodb:UpdateItem",
          "dynamodb:DeleteItem",
          "dynamodb:Query",
          "dynamodb:Scan"
        ]
        Resource = [
          aws_dynamodb_table.tokens_table.arn,
          "${aws_dynamodb_table.tokens_table.arn}/index/*"
        ]
      }
    ]
  })
}

# Attach policy to role
resource "aws_iam_role_policy_attachment" "lambda_policy_attachment" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = aws_iam_policy.lambda_policy.arn
}

# Lambda function
resource "aws_lambda_function" "box_lambda" {
  filename         = "box-lambda-function.zip"
  function_name    = "box-access-token-handler-${var.environment}"
  role            = aws_iam_role.lambda_role.arn
  handler         = "index.handler"
  source_code_hash = filebase64sha256("box-lambda-function.zip")
  runtime         = "nodejs22.x"
  timeout         = 30
  memory_size     = 256

  environment {
    variables = {
      TOKEN_TABLE_NAME = aws_dynamodb_table.tokens_table.name
      BOX_SECRET_NAME  = aws_secretsmanager_secret.box_credentials.name
    }
  }

  tags = {
    Name        = "Box Access Token Handler"
    Environment = var.environment
  }
}

# API Gateway
resource "aws_api_gateway_rest_api" "box_api" {
  name        = "box-lambda-api-${var.environment}"
  description = "API Gateway for Box Lambda function"

  tags = {
    Name        = "Box Lambda API"
    Environment = var.environment
  }
}

resource "aws_api_gateway_resource" "box_token" {
  rest_api_id = aws_api_gateway_rest_api.box_api.id
  parent_id   = aws_api_gateway_rest_api.box_api.root_resource_id
  path_part   = "box"
}

resource "aws_api_gateway_resource" "token_path" {
  rest_api_id = aws_api_gateway_rest_api.box_api.id
  parent_id   = aws_api_gateway_resource.box_token.id
  path_part   = "token"
}

resource "aws_api_gateway_resource" "token_with_id" {
  rest_api_id = aws_api_gateway_rest_api.box_api.id
  parent_id   = aws_api_gateway_resource.token_path.id
  path_part   = "{folderId}"
}

resource "aws_api_gateway_method" "post_token" {
  rest_api_id   = aws_api_gateway_rest_api.box_api.id
  resource_id   = aws_api_gateway_resource.token_path.id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_method" "get_token" {
  rest_api_id   = aws_api_gateway_rest_api.box_api.id
  resource_id   = aws_api_gateway_resource.token_with_id.id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "post_lambda" {
  rest_api_id = aws_api_gateway_rest_api.box_api.id
  resource_id = aws_api_gateway_resource.token_path.id
  http_method = aws_api_gateway_method.post_token.http_method

  integration_http_method = "POST"
  type                   = "AWS_PROXY"
  uri                    = aws_lambda_function.box_lambda.invoke_arn
}

resource "aws_api_gateway_integration" "get_lambda" {
  rest_api_id = aws_api_gateway_rest_api.box_api.id
  resource_id = aws_api_gateway_resource.token_with_id.id
  http_method = aws_api_gateway_method.get_token.http_method

  integration_http_method = "POST"
  type                   = "AWS_PROXY"
  uri                    = aws_lambda_function.box_lambda.invoke_arn
}

resource "aws_lambda_permission" "api_gateway_post" {
  statement_id  = "AllowExecutionFromAPIGatewayPOST"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.box_lambda.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.box_api.execution_arn}/*/*"
}

resource "aws_lambda_permission" "api_gateway_get" {
  statement_id  = "AllowExecutionFromAPIGatewayGET"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.box_lambda.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.box_api.execution_arn}/*/*"
}

resource "aws_api_gateway_deployment" "box_api_deployment" {
  depends_on = [
    aws_api_gateway_integration.post_lambda,
    aws_api_gateway_integration.get_lambda,
  ]

  rest_api_id = aws_api_gateway_rest_api.box_api.id
  stage_name  = var.environment
}

# Outputs
output "api_gateway_url" {
  description = "API Gateway URL"
  value       = aws_api_gateway_deployment.box_api_deployment.invoke_url
}

output "lambda_function_name" {
  description = "Lambda function name"
  value       = aws_lambda_function.box_lambda.function_name
}

output "dynamodb_table_name" {
  description = "DynamoDB table name"
  value       = aws_dynamodb_table.tokens_table.name
}

output "secrets_manager_secret_arn" {
  description = "Secrets Manager secret ARN"
  value       = aws_secretsmanager_secret.box_credentials.arn
}
