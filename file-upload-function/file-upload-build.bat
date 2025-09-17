@echo off
REM Build script for Box File Upload Lambda Function (Windows)
REM Creates a deployment package for manual upload to AWS Lambda

echo 🔨 Building Box File Upload Lambda Function deployment package...

REM Configuration
set PACKAGE_NAME=box-file-upload-function.zip
set FUNCTION_NAME=box-file-upload-handler

REM Clean up any existing package
if exist "%PACKAGE_NAME%" (
    echo 🧹 Cleaning up existing package...
    del "%PACKAGE_NAME%"
)

REM Create the deployment package using PowerShell
echo 📦 Creating deployment package...
powershell -Command "Compress-Archive -Path 'file-upload-handler.js','file-upload-package.json' -DestinationPath '%PACKAGE_NAME%' -Force"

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
    echo 6. Set handler to: file-upload-handler.handler
    echo 7. Configure environment variables:
    echo    - BOX_SECRET_NAME: box-lambda-function-dev-box-credentials
    echo 8. Set memory to 512MB and timeout to 30 seconds
    echo.
    echo 🔧 Don't forget to:
    echo - Set up API Gateway integration with X-API-Key
    echo - Configure CORS for browser uploads
    echo - Set up IAM permissions for Secrets Manager
    echo - Update Secrets Manager with accessToken field
    echo - Test with a sample file upload
) else (
    echo ❌ Failed to create package!
    exit /b 1
)
