const { SecretsManagerClient, GetSecretValueCommand } = require('@aws-sdk/client-secrets-manager');
const https = require('https');
const parser = require('lambda-multipart-parser');

// Initialize AWS SDK v3 clients
const secretsManager = new SecretsManagerClient({});

// Configuration
const SECRET_NAME = process.env.BOX_SECRET_NAME || 'box-api-credentials';
const MAX_FILE_SIZE = 100 * 1024 * 1024; // 100MB limit
const ALLOWED_FILE_TYPES = ['image/jpeg', 'image/png', 'image/gif', 'application/pdf', 'text/plain', 'application/msword', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'];

/**
 * Lambda function to handle file uploads to Box
 * @param {Object} event - Lambda event object from API Gateway
 * @param {Object} context - Lambda context object
 * @returns {Object} Response object
 */
exports.handler = async (event, context) => {
    try {
        console.log('=== LAMBDA FUNCTION INVOKED ===');
        console.log('Received file upload event:', JSON.stringify(event, null, 2));
        console.log('Event headers:', event.headers);
        console.log('Event body type:', typeof event.body);
        console.log('Event isBase64Encoded:', event.isBase64Encoded);
        
        // Parse the multipart form data using the utility
        console.log('Parsing multipart form data...');
        const parsedData = await parser.parse(event);
        console.log('Parsed data keys:', Object.keys(parsedData));
        console.log('Files found:', parsedData.files ? parsedData.files.length : 0);
        
        // Extract file and attributes
        const file = parsedData.files && parsedData.files[0] ? parsedData.files[0] : null;
        const attributes = parsedData.attributes;
        
        if (!file || !attributes) {
            console.log('Missing fields - file:', !!file, 'attributes:', !!attributes);
            return createResponse(400, {
                error: 'Missing required fields',
                message: 'Both file and attributes are required'
            });
        }

        // Parse attributes JSON
        console.log('Attributes string:', attributes);
        let attributesObj;
        try {
            attributesObj = JSON.parse(attributes);
            console.log('Parsed attributes:', attributesObj);
        } catch (error) {
            console.error('JSON parse error:', error);
            return createResponse(400, {
                error: 'Invalid attributes format',
                message: 'Attributes must be valid JSON'
            });
        }

        if (!attributesObj.name || !attributesObj.parent || !attributesObj.parent.id) {
            return createResponse(400, {
                error: 'Invalid attributes',
                message: 'Attributes must contain name and parent.id'
            });
        }

        // Validate file
        console.log('File object:', {
            filename: file.filename,
            size: file.content ? file.content.length : 0,
            contentType: file.contentType
        });
        
        const validationResult = validateFile(file);
        if (!validationResult.valid) {
            console.log('File validation failed:', validationResult.message);
            return createResponse(400, {
                error: 'File validation failed',
                message: validationResult.message
            });
        }

        // Get Box access token from Secrets Manager
        console.log('Retrieving access token from Secrets Manager...');
        const accessToken = await getBoxAccessToken();
        if (!accessToken) {
            console.error('Failed to retrieve access token');
            return createResponse(500, {
                error: 'Failed to retrieve access token',
                message: 'Unable to get Box access token from Secrets Manager'
            });
        }
        console.log('Access token retrieved successfully');

        // Upload file to Box
        console.log('Uploading file to Box...');
        const uploadResult = await uploadFileToBox(file, attributesObj, accessToken);
        console.log('Upload result:', uploadResult);
        
        return createResponse(200, {
            success: true,
            message: 'File uploaded successfully',
            fileId: uploadResult.id,
            fileName: uploadResult.name,
            folderId: attributesObj.parent.id,
            size: file.content ? file.content.length : 0,
            uploadedAt: new Date().toISOString()
        });
        
    } catch (error) {
        console.error('=== ERROR IN LAMBDA FUNCTION ===');
        console.error('Error in file upload handler:', error);
        console.error('Error stack:', error.stack);
        
        return createResponse(500, {
            error: 'Internal server error',
            message: error.message
        });
    }
};

// Multipart parsing is now handled by the lambda-multipart-parser utility

/**
 * Validate uploaded file
 * @param {Object} file - File object
 * @returns {Object} Validation result
 */
function validateFile(file) {
    if (!file) {
        return { valid: false, message: 'No file provided' };
    }

    const fileSize = file.content ? file.content.length : 0;
    if (fileSize > MAX_FILE_SIZE) {
        return { 
            valid: false, 
            message: `File size exceeds maximum allowed size of ${MAX_FILE_SIZE / (1024 * 1024)}MB` 
        };
    }

    if (!ALLOWED_FILE_TYPES.includes(file.contentType)) {
        return { 
            valid: false, 
            message: `File type ${file.contentType} is not allowed. Allowed types: ${ALLOWED_FILE_TYPES.join(', ')}` 
        };
    }

    return { valid: true };
}

/**
 * Get Box access token from Secrets Manager
 * @returns {String|null} Access token or null if not found
 */
async function getBoxAccessToken() {
    try {
        console.log('Retrieving secret:', SECRET_NAME);
        const command = new GetSecretValueCommand({
            SecretId: SECRET_NAME
        });
        const secretValue = await secretsManager.send(command);
        
        console.log('Secret retrieved successfully');
        const credentials = JSON.parse(secretValue.SecretString);
        console.log('Secret keys:', Object.keys(credentials));
        
        if (!credentials.box_credentials) {
            throw new Error('No access token found in secret');
        }
        
        console.log('Access token found in secret');
        return credentials.box_credentials;
    } catch (error) {
        console.error('Error retrieving access token:', error);
        return null;
    }
}

/**
 * Upload file to Box using the Box API
 * @param {Object} file - File object
 * @param {Object} attributes - Box file attributes
 * @param {String} accessToken - Box access token
 * @returns {Object} Upload result
 */
async function uploadFileToBox(file, attributes, accessToken) {
    return new Promise((resolve, reject) => {
        const boundary = '----formdata-' + Math.random().toString(36);
        
        console.log('Creating multipart form data for Box upload...');
        console.log('File attributes:', attributes);
        console.log('File info:', { filename: file.filename, size: file.content ? file.content.length : 0, contentType: file.contentType });
        
        // Create multipart form data matching the curl format
        let formData = '';
        formData += `--${boundary}\r\n`;
        formData += `Content-Disposition: form-data; name="attributes"\r\n\r\n`;
        formData += JSON.stringify(attributes) + '\r\n';
        
        formData += `--${boundary}\r\n`;
        formData += `Content-Disposition: form-data; name="file"; filename="${attributes.name}"\r\n`;
        formData += `Content-Type: ${file.contentType}\r\n\r\n`;
        
        const formDataBuffer = Buffer.concat([
            Buffer.from(formData, 'utf8'),
            file.content,
            Buffer.from(`\r\n--${boundary}--\r\n`, 'utf8')
        ]);
        
        console.log('Form data buffer size:', formDataBuffer.length);

        const options = {
            hostname: 'upload.box.com',
            port: 443,
            path: '/api/2.0/files/content',
            method: 'POST',
            headers: {
                'Authorization': `Bearer ${accessToken}`,
                'Content-Type': `multipart/form-data; boundary=${boundary}`,
                'Content-Length': formDataBuffer.length
            }
        };
        
        console.log('HTTP request options:', {
            hostname: options.hostname,
            path: options.path,
            method: options.method,
            headers: {
                'Authorization': 'Bearer [REDACTED]',
                'Content-Type': options.headers['Content-Type'],
                'Content-Length': options.headers['Content-Length']
            }
        });

        const req = https.request(options, (res) => {
            let data = '';
            
            console.log('Box API response status:', res.statusCode);
            console.log('Box API response headers:', res.headers);
            
            res.on('data', (chunk) => {
                data += chunk;
            });
            
            res.on('end', () => {
                console.log('Box API response data:', data);
                try {
                    const response = JSON.parse(data);
                    
                    if (res.statusCode !== 201) {
                        console.error('Box API error:', response);
                        throw new Error(`Box API error: ${response.message || 'Upload failed'}`);
                    }
                    
                    console.log('Box API success response:', response);
                    resolve({
                        id: response.entries[0].id,
                        name: response.entries[0].name,
                        size: response.entries[0].size
                    });
                } catch (error) {
                    console.error('Error parsing Box API response:', error);
                    reject(error);
                }
            });
        });
        
        req.on('error', (error) => {
            console.error('HTTP request error:', error);
            reject(new Error(`Upload request failed: ${error.message}`));
        });
        
        console.log('Sending request to Box API...');
        req.write(formDataBuffer);
        req.end();
    });
}

/**
 * Create standardized API Gateway response
 * @param {Number} statusCode - HTTP status code
 * @param {Object} body - Response body
 * @returns {Object} API Gateway response
 */
function createResponse(statusCode, body) {
    return {
        statusCode: statusCode,
        headers: {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*',
            'Access-Control-Allow-Headers': 'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token',
            'Access-Control-Allow-Methods': 'POST,OPTIONS'
        },
        body: JSON.stringify(body)
    };
}
