#!/bin/bash
set -e

STACK_NAME=${1:-"my-nestjs-app"}

echo "🚀 Starting deployment process..."
echo "   Stack Name: $STACK_NAME"
echo ""

# Step 1: 构建应用
echo "=========================================="
echo "📦 Step 1/5: Building application with Webpack..."
echo "=========================================="
./build.sh

# Step 2: SAM Build
echo ""
echo "=========================================="
echo "🔨 Step 2/5: SAM Build..."
echo "=========================================="
sam build

# Step 3: SAM Deploy
echo ""
echo "=========================================="
echo "☁️  Step 3/5: Deploying to AWS..."
echo "=========================================="
if [ ! -f samconfig.toml ]; then
    echo "First deployment detected, using --guided mode..."
    echo "Please provide the following information when prompted:"
    echo "  - Stack Name: $STACK_NAME (or press Enter to use default)"
    echo "  - AWS Region: e.g., us-east-1, ap-northeast-1, etc."
    echo "  - DatabaseUrl: Your Supabase PostgreSQL connection string"
    echo ""
    sam deploy --guided --stack-name "$STACK_NAME"
else
    sam deploy --stack-name "$STACK_NAME"
fi

# Step 4: 获取部署信息
echo ""
echo "=========================================="
echo "📝 Step 4/5: Retrieving deployment information..."
echo "=========================================="

# 获取 API Endpoint
API_ENDPOINT=$(aws cloudformation describe-stacks \
    --stack-name "$STACK_NAME" \
    --query "Stacks[0].Outputs[?OutputKey=='ApiEndpoint'].OutputValue" \
    --output text 2>/dev/null || echo "")

# 获取 S3 Bucket 名称
S3_BUCKET=$(aws cloudformation describe-stacks \
    --stack-name "$STACK_NAME" \
    --query "Stacks[0].Outputs[?OutputKey=='S3BucketName'].OutputValue" \
    --output text 2>/dev/null || echo "")

# 获取 S3 Website URL
S3_WEBSITE_URL=$(aws cloudformation describe-stacks \
    --stack-name "$STACK_NAME" \
    --query "Stacks[0].Outputs[?OutputKey=='S3WebsiteURL'].OutputValue" \
    --output text 2>/dev/null || echo "")

if [ -z "$API_ENDPOINT" ]; then
    echo "❌ Error: Failed to retrieve deployment information"
    echo "   Please check your CloudFormation stack: $STACK_NAME"
    exit 1
fi

echo "✅ Deployment information retrieved successfully"
echo "   API Endpoint: $API_ENDPOINT"
echo "   S3 Bucket: $S3_BUCKET"
echo "   S3 Website URL: $S3_WEBSITE_URL"

# Step 5: 上传静态文件到 S3
echo ""
echo "=========================================="
echo "📤 Step 5/5: Uploading static files to S3..."
echo "=========================================="

if [ -d "./public" ] && [ -n "$S3_BUCKET" ]; then
    echo "Uploading files from ./public to S3 bucket: $S3_BUCKET"

    # 上传非 HTML 文件（长缓存）
    aws s3 sync ./public s3://$S3_BUCKET/ \
        --delete \
        --cache-control "public, max-age=31536000" \
        --exclude "*.html"

    # 上传 HTML 文件（短缓存）
    aws s3 sync ./public s3://$S3_BUCKET/ \
        --cache-control "public, max-age=300" \
        --exclude "*" \
        --include "*.html"

    echo "✅ Static files uploaded successfully"
else
    if [ ! -d "./public" ]; then
        echo "⚠️  Warning: ./public directory not found, skipping static file upload"
    fi
fi

# 完成
echo ""
echo "=========================================="
echo "✅ Deployment Complete!"
echo "=========================================="
echo ""
echo "📊 Deployment Summary:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# 显示所有输出
aws cloudformation describe-stacks \
    --stack-name "$STACK_NAME" \
    --query "Stacks[0].Outputs[*].[OutputKey,OutputValue]" \
    --output table 2>/dev/null || echo "Failed to retrieve stack outputs"

echo ""
echo "🌐 Quick Access URLs:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  API Endpoint:     $API_ENDPOINT"
if [ -n "$S3_WEBSITE_URL" ]; then
    echo "  Static Website:   $S3_WEBSITE_URL"
fi
echo ""
echo "💡 Next Steps:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  1. Test your API:"
echo "     curl $API_ENDPOINT"
echo ""
echo "  2. View CloudWatch Logs:"
echo "     sam logs --stack-name $STACK_NAME --tail"
echo ""
echo "  3. Update deployment:"
echo "     ./deploy.sh $STACK_NAME"
echo ""
echo "  4. Clean up resources:"
echo "     sam delete --stack-name $STACK_NAME"
echo ""
