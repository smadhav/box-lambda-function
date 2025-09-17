# Box File Upload Lambda Function

This AWS Lambda function handles file uploads from browsers and uploads them directly to Box using the Box API. It uses a constant access token stored in AWS Secrets Manager.

## Features

- ✅ **Browser File Uploads**: Handles multipart/form-data from web browsers
- ✅ **Box API Integration**: Direct upload to Box using constant access token
- ✅ **File Validation**: Size limits, file type restrictions, and security checks
- ✅ **Constant Access Token**: Uses persistent token from Secrets Manager
- ✅ **API Gateway Integration**: RESTful endpoints for file uploads
- ✅ **CORS Support**: Cross-origin requests from web applications
- ✅ **Error Handling**: Comprehensive error responses and logging

## Architecture

```
Browser → API Gateway → Lambda Function → Box API
                    ↓
            Secrets Manager (Access Token)
```

## API Endpoints

### POST /fileupload/newfile
Upload a file to a specific Box folder.

**Request:**
- Headers:
  - `X-API-Key`: Your API Gateway API key
- Content-Type: `multipart/form-data`
- Body:
  - `attributes` (required): JSON string with file name and parent folder ID
  - `file` (required): File to upload

**Example Request:**
```bash
curl --location 'https://qjidiegyfh.execute-api.us-west-2.amazonaws.com/test/fileupload/newfile' \
--header 'X-API-Key: <your-api-key>' \
--form 'attributes="{\"name\":\"test_3.docx\", \"parent\":{\"id\":\"333824531143\"}}"' \
--form 'file=@"/path/to/your/file.pdf"'
```

**Response:**
```json
{
  "success": true,
  "message": "File uploaded successfully",
  "fileId": "123456789",
  "fileName": "test_3.docx",
  "folderId": "333824531143",
  "size": 1024000,
  "uploadedAt": "2024-01-15T10:30:00.000Z"
}
```

## File Validation

### Supported File Types
- Images: JPEG, PNG, GIF
- Documents: PDF, TXT, DOC, DOCX
- Maximum file size: 100MB

### Validation Rules
- File size must not exceed 100MB
- File type must be in the allowed list
- Valid access token must exist in Secrets Manager
- Attributes must contain valid JSON with name and parent.id

## Prerequisites

1. **Secrets Manager**: Box access token must be configured
2. **API Gateway**: REST API with X-API-Key authentication
3. **Valid Access Token**: A valid Box access token must be stored in Secrets Manager

## Deployment

### Option 1: Using Terraform

1. **Configure variables:**
   ```bash
   cd file-upload-terraform
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your values
   ```

2. **Deploy infrastructure:**
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

### Option 2: Using Serverless Framework

```bash
serverless deploy --config file-upload-serverless.yml
```

### Option 3: Manual Deployment

1. **Create the zip file:**
   ```bash
   npm run package
   ```

2. **Upload to Lambda:**
   - Function name: `box-file-upload-handler-dev`
   - Runtime: Node.js 22.x
   - Handler: `file-upload-handler.handler`
   - Memory: 512MB
   - Timeout: 30 seconds

3. **Set environment variables:**
   - `BOX_SECRET_NAME`: `box-lambda-function-dev-box-credentials`

4. **Configure API Gateway:**
   - Create REST API
   - Add POST method to `/fileupload/newfile`
   - Enable CORS
   - Set binary media types: `multipart/form-data`
   - Configure X-API-Key authentication

## Usage Examples

### JavaScript (Browser)

```javascript
const formData = new FormData();
formData.append('attributes', JSON.stringify({
    name: 'my-document.pdf',
    parent: { id: '333824531143' }
}));
formData.append('file', fileInput.files[0]);

const response = await fetch('https://qjidiegyfh.execute-api.us-west-2.amazonaws.com/test/fileupload/newfile', {
    method: 'POST',
    headers: {
        'X-API-Key': 'your-api-key'
    },
    body: formData
});

const result = await response.json();
console.log('Upload result:', result);
```

### cURL

```bash
curl --location 'https://qjidiegyfh.execute-api.us-west-2.amazonaws.com/test/fileupload/newfile' \
--header 'X-API-Key: <your-api-key>' \
--form 'attributes="{\"name\":\"test_3.docx\", \"parent\":{\"id\":\"333824531143\"}}"' \
--form 'file=@"/path/to/your/file.pdf"'
```

### HTML Form

```html
<form action="https://qjidiegyfh.execute-api.us-west-2.amazonaws.com/test/fileupload/newfile" method="POST" enctype="multipart/form-data">
    <input type="hidden" name="attributes" value='{"name":"my-file.pdf","parent":{"id":"333824531143"}}'>
    <input type="file" name="file" required>
    <input type="hidden" name="X-API-Key" value="your-api-key">
    <button type="submit">Upload</button>
</form>
```

## Error Handling

### Common Error Responses

**400 Bad Request:**
```json
{
  "error": "Missing required fields",
  "message": "Both file and attributes are required"
}
```

**400 Invalid Attributes:**
```json
{
  "error": "Invalid attributes",
  "message": "Attributes must contain name and parent.id"
}
```

**400 File Validation Error:**
```json
{
  "error": "File validation failed",
  "message": "File size exceeds maximum allowed size of 100MB"
}
```

**500 Internal Server Error:**
```json
{
  "error": "Failed to retrieve access token",
  "message": "Unable to get Box access token from Secrets Manager"
}
```

**500 Internal Server Error:**
```json
{
  "error": "Internal server error",
  "message": "Box API error: Upload failed"
}
```

## Testing

### Using the Test HTML Page

1. Open `test-upload.html` in a web browser
2. Enter a valid Box folder ID
3. Select a file to upload
4. Click "Upload File"
5. Check the response for success/error details

### Using cURL

```bash
# Test with a sample file
curl --location 'https://qjidiegyfh.execute-api.us-west-2.amazonaws.com/test/fileupload/newfile' \
--header 'X-API-Key: <your-api-key>' \
--form 'attributes="{\"name\":\"test-file.txt\", \"parent\":{\"id\":\"333824531143\"}}"' \
--form 'file=@test-file.txt'
```

## Security Considerations

1. **File Type Validation**: Only allowed file types are accepted
2. **Size Limits**: Maximum file size prevents abuse
3. **API Key Authentication**: X-API-Key header required for access
4. **CORS Configuration**: Properly configured for browser security
5. **Input Sanitization**: File names and attributes are validated

## Monitoring and Logging

- **CloudWatch Logs**: All upload attempts are logged
- **Error Tracking**: Detailed error messages for debugging
- **Performance**: Function timeout and memory usage monitoring
- **API Gateway**: Request/response logging and metrics

## Troubleshooting

### Common Issues

1. **"Failed to retrieve access token"**
   - Check if the secret exists in Secrets Manager
   - Verify the secret contains an `accessToken` field
   - Ensure Lambda has permission to access the secret

2. **"Invalid attributes"**
   - Ensure attributes is valid JSON
   - Check that attributes contains `name` and `parent.id`
   - Verify the folder ID exists in Box

3. **"File validation failed"**
   - Check file size (must be ≤ 100MB)
   - Verify file type is supported
   - Ensure file is not corrupted

4. **"Box API error"**
   - Verify the access token is valid and not expired
   - Check if the folder ID exists in Box
   - Ensure the app has upload permissions

5. **CORS Issues**
   - Verify API Gateway CORS is properly configured
   - Check browser console for CORS errors
   - Ensure preflight OPTIONS requests are handled

### Debug Mode

Enable detailed logging by checking CloudWatch logs for the Lambda function.

## Cost Optimization

- **Lambda**: Pay per upload request
- **API Gateway**: Pay per API call
- **Secrets Manager**: $0.40 per secret per month
- **Box API**: No additional costs (uses existing access token)

## Required Secret Structure

Your AWS Secrets Manager secret should contain:

```json
{
  "accessToken": "your-box-access-token-here"
}
```

## Integration with Existing System

This file upload function integrates with your existing Box setup:

1. **Shared Secrets Manager**: Uses the same secret for access token
2. **Consistent Configuration**: Same environment variables and IAM permissions
3. **Independent Deployment**: Can be deployed separately from the main function

## Support

For issues or questions:
1. Check CloudWatch logs for detailed error messages
2. Verify all prerequisites are met
3. Test with the provided HTML test page
4. Review the troubleshooting section

## License

MIT License - see LICENSE file for details.
