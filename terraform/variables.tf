variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "us-west-2"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
  
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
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

variable "box_subject_type" {
  description = "Box Subject Type (usually 'enterprise')"
  type        = string
  default     = "enterprise"
}

variable "box_subject_id" {
  description = "Box Enterprise ID"
  type        = string
  sensitive   = true
}

variable "lambda_timeout" {
  description = "Lambda function timeout in seconds"
  type        = number
  default     = 30
}

variable "lambda_memory_size" {
  description = "Lambda function memory size in MB"
  type        = number
  default     = 256
}

variable "token_ttl" {
  description = "Access token TTL in seconds"
  type        = number
  default     = 3600
}
