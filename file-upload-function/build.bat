@echo off
REM Build script for Box Lambda Function (Windows)
REM Creates a deployment package for manual upload to AWS Lambda

echo 🔨 Building Box Lambda Function deployment package...

REM Configuration
set PACKAGE_NAME=box-lambda-function.zip
set FUNCTION_NAME=box-access-token-handler

REM Clean up any existing package
if exist "%PACKAGE_NAME%" (
    echo 🧹 Cleaning up existing package...
    del "%PACKAGE_NAME%"
)

REM Create the deployment package using PowerShell
echo 📦 Creating deployment package...
powershell -Command "Compress-Archive -Path 'index.js','package.json' -DestinationPath '%PACKAGE_NAME%' -Force"

REM Check if package was created successfully
if exist "%PACKAGE_NAME%" (
    echo ✅ Package created successfully!
    echo 📁 Package name: %PACKAGE_NAME%
    echo.
    echo 🚀 Ready for manual upload to AWS Lambda!
    echo.
    echo 📋 Manual Upload Instructions:
    echo 1. Go to AWS Lambda Console (us-west-2 region)
    echo 2. Create a new function or select existing function
    echo 3. Function name: %FUNCTION_NAME%
    echo 4. Runtime: Node.js 22.x
    echo 5. Upload the %PACKAGE_NAME% file
    echo 6. Set handler to: index.handler
    echo 7. Configure environment variables:
    echo    - TOKEN_TABLE_NAME: box-lambda-function-dev-tokens
    echo    - BOX_SECRET_NAME: box-lambda-function-dev-box-credentials
    echo.
    echo 🔧 Don't forget to:
    echo - Set up DynamoDB table
    echo - Configure Secrets Manager with Box API credentials
    echo - Set up IAM permissions
) else (
    echo ❌ Failed to create package!
    exit /b 1
)
