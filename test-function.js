const { LambdaClient, InvokeCommand } = require('@aws-sdk/client-lambda');

// Configuration
const REGION = 'us-west-2';
const FUNCTION_NAME = 'box-access-token-handler-dev';

// Initialize Lambda client
const lambda = new LambdaClient({ region: REGION });

/**
 * Test the Lambda function with different scenarios
 */
async function testLambdaFunction() {
    console.log('🧪 Testing Box Lambda Function...\n');

    // Test 1: Valid folder ID
    console.log('Test 1: Valid folder ID');
    try {
        const result1 = await invokeLambda({
            'folder-id': 'test-folder-123'
        });
        console.log('✅ Success:', JSON.parse(result1.Payload));
    } catch (error) {
        console.log('❌ Error:', error.message);
    }

    // Test 2: Missing folder ID
    console.log('\nTest 2: Missing folder ID');
    try {
        const result2 = await invokeLambda({});
        console.log('✅ Success:', JSON.parse(result2.Payload));
    } catch (error) {
        console.log('❌ Error:', error.message);
    }

    // Test 3: Different input format
    console.log('\nTest 3: Different input format (folderId)');
    try {
        const result3 = await invokeLambda({
            folderId: 'test-folder-456'
        });
        console.log('✅ Success:', JSON.parse(result3.Payload));
    } catch (error) {
        console.log('❌ Error:', error.message);
    }

    // Test 4: API Gateway format
    console.log('\nTest 4: API Gateway format');
    try {
        const result4 = await invokeLambda({
            pathParameters: {
                folderId: 'test-folder-789'
            }
        });
        console.log('✅ Success:', JSON.parse(result4.Payload));
    } catch (error) {
        console.log('❌ Error:', error.message);
    }
}

/**
 * Invoke the Lambda function
 * @param {Object} payload - Event payload
 * @returns {Object} Lambda response
 */
async function invokeLambda(payload) {
    const command = new InvokeCommand({
        FunctionName: FUNCTION_NAME,
        InvocationType: 'RequestResponse',
        Payload: JSON.stringify(payload)
    });

    return await lambda.send(command);
}

// Run tests
testLambdaFunction().catch(console.error);
