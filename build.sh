#!/bin/bash

# Build script for Box Lambda Function
# Creates a deployment package for manual upload to AWS Lambda

set -e

echo "🔨 Building Box Lambda Function deployment package..."

# Configuration
PACKAGE_NAME="box-lambda-function.zip"
FUNCTION_NAME="box-access-token-handler"

# Clean up any existing package
if [ -f "$PACKAGE_NAME" ]; then
    echo "🧹 Cleaning up existing package..."
    rm -f "$PACKAGE_NAME"
fi

# Create the deployment package
echo "📦 Creating deployment package..."
zip -r "$PACKAGE_NAME" . \
    -x "*.git*" \
    -x "*.DS_Store*" \
    -x "terraform/*" \
    -x "*.tfvars*" \
    -x "deploy.sh" \
    -x "README.md" \
    -x "test-function.js" \
    -x "retrieve-token.js" \
    -x "build.sh" \
    -x "*.zip" \
    -x "node_modules/*" \
    -x ".env*" \
    -x "*.log"

# Check if package was created successfully
if [ -f "$PACKAGE_NAME" ]; then
    PACKAGE_SIZE=$(du -h "$PACKAGE_NAME" | cut -f1)
    echo "✅ Package created successfully!"
    echo "📁 Package name: $PACKAGE_NAME"
    echo "📏 Package size: $PACKAGE_SIZE"
    echo ""
    echo "🚀 Ready for manual upload to AWS Lambda!"
    echo ""
    echo "📋 Manual Upload Instructions:"
    echo "1. Go to AWS Lambda Console (us-west-2 region)"
    echo "2. Create a new function or select existing function"
    echo "3. Function name: $FUNCTION_NAME"
    echo "4. Runtime: Node.js 22.x"
    echo "5. Upload the $PACKAGE_NAME file"
    echo "6. Set handler to: index.handler"
    echo "7. Configure environment variables:"
    echo "   - TOKEN_TABLE_NAME: box-lambda-function-dev-tokens"
    echo "   - BOX_SECRET_NAME: box-lambda-function-dev-box-credentials"
    echo ""
    echo "🔧 Don't forget to:"
    echo "- Set up DynamoDB table"
    echo "- Configure Secrets Manager with Box API credentials"
    echo "- Set up IAM permissions"
else
    echo "❌ Failed to create package!"
    exit 1
fi
