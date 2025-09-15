const { DynamoDBClient } = require('@aws-sdk/client-dynamodb');
const { DynamoDBDocumentClient, PutCommand } = require('@aws-sdk/lib-dynamodb');
const { SecretsManagerClient, GetSecretValueCommand } = require('@aws-sdk/client-secrets-manager');
const https = require('https');
const querystring = require('querystring');

// Initialize AWS SDK v3 clients
const dynamodbClient = new DynamoDBClient({});
const dynamodb = DynamoDBDocumentClient.from(dynamodbClient);
const secretsManager = new SecretsManagerClient({});

// Configuration
const TABLE_NAME = process.env.TOKEN_TABLE_NAME || 'BoxAccessTokens';
const SECRET_NAME = process.env.BOX_SECRET_NAME || 'box-api-credentials';
const TOKEN_TTL = 3600; // 1 hour in seconds

/**
 * Lambda function to generate and store Box API access tokens
 * @param {Object} event - Lambda event object
 * @param {Object} context - Lambda context object
 * @returns {Object} Response object
 */
exports.handler = async (event, context) => {
    try {
        console.log('Received event:', JSON.stringify(event, null, 2));
        
        // Extract folder-id from event
        const folderId = event['folder-id'] || event.folderId || event.pathParameters?.folderId;
        
        if (!folderId) {
            return {
                statusCode: 400,
                headers: {
                    'Content-Type': 'application/json',
                    'Access-Control-Allow-Origin': '*'
                },
                body: JSON.stringify({
                    error: 'folder-id is required',
                    message: 'Please provide a valid folder-id in the request'
                })
            };
        }

        // Get Box API credentials from AWS Secrets Manager
        const credentials = await getBoxCredentials();
        
        // Generate access token using Box API
        const accessToken = await generateBoxAccessToken(credentials);
        
        // Store access token temporarily with folder-id as key
        await storeAccessToken(folderId, accessToken);
        
        return {
            statusCode: 200,
            headers: {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            body: JSON.stringify({
                success: true,
                folderId: folderId,
                message: 'Access token generated and stored successfully',
                expiresAt: new Date(Date.now() + TOKEN_TTL * 1000).toISOString()
            })
        };
        
    } catch (error) {
        console.error('Error in Lambda function:', error);
        
        return {
            statusCode: 500,
            headers: {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            body: JSON.stringify({
                error: 'Internal server error',
                message: error.message
            })
        };
    }
};

/**
 * Retrieve Box API credentials from AWS Secrets Manager
 * @returns {Object} Credentials object with clientId and clientSecret
 */
async function getBoxCredentials() {
    try {
        const command = new GetSecretValueCommand({
            SecretId: SECRET_NAME
        });
        const secretValue = await secretsManager.send(command);
        
        const credentials = JSON.parse(secretValue.SecretString);
        
        if (!credentials.clientId || !credentials.clientSecret || !credentials.boxSubjectId) {
            throw new Error('Invalid credentials: clientId, clientSecret, and boxSubjectId are required');
        }
        
        return {
            clientId: credentials.clientId,
            clientSecret: credentials.clientSecret,
            boxSubjectType: credentials.boxSubjectType || 'enterprise',
            boxSubjectId: credentials.boxSubjectId
        };
    } catch (error) {
        console.error('Error retrieving credentials:', error);
        throw new Error(`Failed to retrieve Box API credentials: ${error.message}`);
    }
}

/**
 * Generate Box API access token using OAuth2 client credentials flow with enterprise authentication
 * @param {Object} credentials - Box API credentials
 * @returns {String} Access token
 */
async function generateBoxAccessToken(credentials) {
    return new Promise((resolve, reject) => {
        const postData = querystring.stringify({
            grant_type: 'client_credentials',
            client_id: credentials.clientId,
            client_secret: credentials.clientSecret,
            box_subject_type: credentials.boxSubjectType || 'enterprise',
            box_subject_id: credentials.boxSubjectId
        });
        
        const options = {
            hostname: 'api.box.com',
            port: 443,
            path: '/oauth2/token',
            method: 'POST',
            headers: {
                'Content-Type': 'application/x-www-form-urlencoded',
                'Content-Length': Buffer.byteLength(postData)
            }
        };
        
        const req = https.request(options, (res) => {
            let data = '';
            
            res.on('data', (chunk) => {
                data += chunk;
            });
            
            res.on('end', () => {
                try {
                    const response = JSON.parse(data);
                    
                    if (res.statusCode !== 200) {
                        throw new Error(`Box API error: ${response.error} - ${response.error_description}`);
                    }
                    
                    if (!response.access_token) {
                        throw new Error('No access token received from Box API');
                    }
                    
                    resolve(response.access_token);
                } catch (error) {
                    reject(error);
                }
            });
        });
        
        req.on('error', (error) => {
            reject(new Error(`Request failed: ${error.message}`));
        });
        
        req.write(postData);
        req.end();
    });
}

/**
 * Store access token in DynamoDB with TTL
 * @param {String} folderId - Folder ID (used as key)
 * @param {String} accessToken - Box API access token
 */
async function storeAccessToken(folderId, accessToken) {
    const ttl = Math.floor(Date.now() / 1000) + TOKEN_TTL;
    
    const params = {
        TableName: TABLE_NAME,
        Item: {
            folderId: folderId,
            accessToken: accessToken,
            createdAt: new Date().toISOString(),
            ttl: ttl
        }
    };
    
    try {
        const command = new PutCommand(params);
        await dynamodb.send(command);
        console.log(`Access token stored for folder ID: ${folderId}`);
    } catch (error) {
        console.error('Error storing access token:', error);
        throw new Error(`Failed to store access token: ${error.message}`);
    }
}
