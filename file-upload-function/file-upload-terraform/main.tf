# Terraform configuration for Box File Upload Lambda Function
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
  default     = "us-west-2"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

# No additional variables needed - uses existing secret

variable "lambda_timeout" {
  description = "Lambda function timeout in seconds"
  type        = number
  default     = 30
}

variable "lambda_memory_size" {
  description = "Lambda function memory size in MB"
  type        = number
  default     = 512
}

# Reference existing Secrets Manager secret
data "aws_secretsmanager_secret" "box_credentials" {
  name = "box-lambda-function-${var.environment}-box-credentials"
}

# IAM Role for Lambda function
resource "aws_iam_role" "file_upload_lambda_role" {
  name = "box-file-upload-function-${var.environment}-role"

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
    Name        = "Box File Upload Lambda Role"
    Environment = var.environment
  }
}

# IAM Policy for Lambda function
resource "aws_iam_policy" "file_upload_lambda_policy" {
  name        = "box-file-upload-function-${var.environment}-policy"
  description = "Policy for Box File Upload Lambda function"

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
        Resource = data.aws_secretsmanager_secret.box_credentials.arn
      }
    ]
  })
}

# Attach policy to role
resource "aws_iam_role_policy_attachment" "file_upload_lambda_policy_attachment" {
  role       = aws_iam_role.file_upload_lambda_role.name
  policy_arn = aws_iam_policy.file_upload_lambda_policy.arn
}

# Lambda function
resource "aws_lambda_function" "file_upload_lambda" {
  filename         = "box-file-upload-function.zip"
  function_name    = "box-file-upload-handler-${var.environment}"
  role            = aws_iam_role.file_upload_lambda_role.arn
  handler         = "file-upload-handler.handler"
  source_code_hash = filebase64sha256("box-file-upload-function.zip")
  runtime         = "nodejs22.x"
  timeout         = var.lambda_timeout
  memory_size     = var.lambda_memory_size

  environment {
    variables = {
      BOX_SECRET_NAME = data.aws_secretsmanager_secret.box_credentials.name
    }
  }

  tags = {
    Name        = "Box File Upload Handler"
    Environment = var.environment
  }
}

# API Gateway
resource "aws_api_gateway_rest_api" "file_upload_api" {
  name        = "box-file-upload-api-${var.environment}"
  description = "API Gateway for Box File Upload Lambda function"

  binary_media_types = ["multipart/form-data"]

  tags = {
    Name        = "Box File Upload API"
    Environment = var.environment
  }
}

resource "aws_api_gateway_resource" "fileupload" {
  rest_api_id = aws_api_gateway_rest_api.file_upload_api.id
  parent_id   = aws_api_gateway_rest_api.file_upload_api.root_resource_id
  path_part   = "fileupload"
}

resource "aws_api_gateway_resource" "newfile" {
  rest_api_id = aws_api_gateway_rest_api.file_upload_api.id
  parent_id   = aws_api_gateway_resource.fileupload.id
  path_part   = "newfile"
}

resource "aws_api_gateway_method" "post_newfile" {
  rest_api_id   = aws_api_gateway_rest_api.file_upload_api.id
  resource_id   = aws_api_gateway_resource.newfile.id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "newfile_lambda" {
  rest_api_id = aws_api_gateway_rest_api.file_upload_api.id
  resource_id = aws_api_gateway_resource.newfile.id
  http_method = aws_api_gateway_method.post_newfile.http_method

  integration_http_method = "POST"
  type                   = "AWS_PROXY"
  uri                    = aws_lambda_function.file_upload_lambda.invoke_arn
  content_handling       = "CONVERT_TO_BINARY"
}

resource "aws_lambda_permission" "api_gateway_newfile" {
  statement_id  = "AllowExecutionFromAPIGatewayNewfile"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.file_upload_lambda.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.file_upload_api.execution_arn}/*/*"
}

resource "aws_api_gateway_deployment" "file_upload_api_deployment" {
  depends_on = [
    aws_api_gateway_integration.newfile_lambda,
  ]

  rest_api_id = aws_api_gateway_rest_api.file_upload_api.id
  stage_name  = var.environment
}

# Outputs
output "file_upload_api_gateway_url" {
  description = "File Upload API Gateway URL"
  value       = aws_api_gateway_deployment.file_upload_api_deployment.invoke_url
}

output "file_upload_lambda_function_name" {
  description = "File Upload Lambda function name"
  value       = aws_lambda_function.file_upload_lambda.function_name
}
