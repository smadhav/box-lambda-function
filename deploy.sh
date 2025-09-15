#!/bin/bash

# Deployment script for Box Lambda Function

set -e

# Configuration
FUNCTION_NAME="box-access-token-handler"
REGION="us-west-2"
ENVIRONMENT="dev"

echo "🚀 Starting deployment of Box Lambda Function..."

# Check if required tools are installed
if ! command -v aws &> /dev/null; then
    echo "❌ AWS CLI is not installed. Please install it first."
    exit 1
fi

if ! command -v zip &> /dev/null; then
    echo "❌ zip command is not available. Please install it first."
    exit 1
fi

# Create deployment package
echo "📦 Creating deployment package..."
if [ -f "box-lambda-function.zip" ]; then
    rm box-lambda-function.zip
fi

zip -r box-lambda-function.zip . -x "*.git*" "*.DS_Store*" "terraform/*" "*.tfvars*" "deploy.sh" "README.md"

# Check if Lambda function exists
if aws lambda get-function --function-name $FUNCTION_NAME-$ENVIRONMENT --region $REGION &> /dev/null; then
    echo "🔄 Updating existing Lambda function..."
    aws lambda update-function-code \
        --function-name $FUNCTION_NAME-$ENVIRONMENT \
        --zip-file fileb://box-lambda-function.zip \
        --region $REGION
else
    echo "❌ Lambda function $FUNCTION_NAME-$ENVIRONMENT does not exist."
    echo "Please create it first using Terraform or AWS Console."
    exit 1
fi

# Clean up
rm box-lambda-function.zip

echo "✅ Deployment completed successfully!"
echo "📝 Lambda function: $FUNCTION_NAME-$ENVIRONMENT"
echo "🌍 Region: $REGION"
