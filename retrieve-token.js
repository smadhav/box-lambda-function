const { DynamoDBClient } = require('@aws-sdk/client-dynamodb');
const { DynamoDBDocumentClient, GetCommand, ScanCommand, DeleteCommand } = require('@aws-sdk/lib-dynamodb');

// Configuration
const REGION = 'us-west-2';
const TABLE_NAME = 'box-lambda-function-dev-tokens';

// Initialize DynamoDB client
const dynamodbClient = new DynamoDBClient({ region: REGION });
const dynamodb = DynamoDBDocumentClient.from(dynamodbClient);

/**
 * Retrieve a stored access token for a specific folder ID
 * @param {string} folderId - The folder ID to retrieve token for
 * @returns {Object} Token information or null if not found
 */
async function retrieveAccessToken(folderId) {
    try {
        const command = new GetCommand({
            TableName: TABLE_NAME,
            Key: {
                folderId: folderId
            }
        });

        const result = await dynamodb.send(command);
        
        if (result.Item) {
            console.log(`✅ Token found for folder ID: ${folderId}`);
            console.log(`📅 Created at: ${result.Item.createdAt}`);
            console.log(`⏰ Expires at: ${new Date(result.Item.ttl * 1000).toISOString()}`);
            console.log(`🔑 Access token: ${result.Item.accessToken}`);
            
            return {
                folderId: result.Item.folderId,
                accessToken: result.Item.accessToken,
                createdAt: result.Item.createdAt,
                expiresAt: new Date(result.Item.ttl * 1000).toISOString(),
                isExpired: Date.now() / 1000 > result.Item.ttl
            };
        } else {
            console.log(`❌ No token found for folder ID: ${folderId}`);
            return null;
        }
    } catch (error) {
        console.error('Error retrieving access token:', error);
        throw error;
    }
}

/**
 * List all stored tokens (for debugging purposes)
 */
async function listAllTokens() {
    try {
        const command = new ScanCommand({
            TableName: TABLE_NAME
        });

        const result = await dynamodb.send(command);
        
        console.log(`📊 Found ${result.Items.length} tokens:`);
        console.log('=====================================');
        
        result.Items.forEach((item, index) => {
            const isExpired = Date.now() / 1000 > item.ttl;
            console.log(`${index + 1}. Folder ID: ${item.folderId}`);
            console.log(`   Created: ${item.createdAt}`);
            console.log(`   Expires: ${new Date(item.ttl * 1000).toISOString()}`);
            console.log(`   Status: ${isExpired ? '❌ Expired' : '✅ Active'}`);
            console.log('---');
        });
        
        return result.Items;
    } catch (error) {
        console.error('Error listing tokens:', error);
        throw error;
    }
}

/**
 * Delete a specific token
 * @param {string} folderId - The folder ID to delete token for
 */
async function deleteToken(folderId) {
    try {
        const command = new DeleteCommand({
            TableName: TABLE_NAME,
            Key: {
                folderId: folderId
            }
        });

        await dynamodb.send(command);
        console.log(`🗑️ Token deleted for folder ID: ${folderId}`);
    } catch (error) {
        console.error('Error deleting token:', error);
        throw error;
    }
}

// Example usage
async function main() {
    const folderId = process.argv[2] || 'test-folder-123';
    
    console.log('🔍 Box Access Token Manager');
    console.log('============================\n');
    
    try {
        // Retrieve specific token
        const token = await retrieveAccessToken(folderId);
        
        if (token) {
            console.log('\n📋 Token Details:');
            console.log(JSON.stringify(token, null, 2));
        }
        
        // List all tokens (uncomment to use)
        // console.log('\n📊 All stored tokens:');
        // await listAllTokens();
        
        // Delete token (uncomment to use)
        // console.log('\n🗑️ Deleting token:');
        // await deleteToken(folderId);
        
    } catch (error) {
        console.error('❌ Operation failed:', error.message);
        process.exit(1);
    }
}

// Run if called directly
if (require.main === module) {
    main();
}

module.exports = {
    retrieveAccessToken,
    listAllTokens,
    deleteToken
};
