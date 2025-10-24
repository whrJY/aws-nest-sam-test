#!/bin/bash
set -e

echo "🔨 Building Lambda function with Webpack 5..."
echo ""

# 清理旧的构建文件
echo "🧹 Cleaning old build artifacts..."
rm -rf dist
rm -rf layer

# 使用 Webpack 打包
echo ""
echo "📦 Bundling with Webpack..."
npm run build

# 验证构建结果
if [ ! -f "dist/lambda.js" ]; then
    echo "❌ Error: Build failed - lambda.js not found"
    exit 1
fi

# 创建 Lambda Layer 目录
echo ""
echo "📦 Creating Lambda Layer..."
mkdir -p layer/nodejs

# 创建 Layer package.json（只包含 serverless-express）
echo ""
echo "📋 Creating Layer package.json..."
cat > layer/nodejs/package.json << 'EOF'
{
  "name": "lambda-layer",
  "version": "1.0.0",
  "dependencies": {
    "@vendia/serverless-express": "^4.12.6"
  }
}
EOF

# 安装 Layer 依赖
echo ""
echo "📥 Installing Layer dependencies..."
cd layer/nodejs
npm install --production --no-optional

# 清理不必要的文件以减小体积
echo ""
echo "🧹 Optimizing Layer size..."
rm -rf node_modules/@types 2>/dev/null || true
find node_modules -name "*.md" -type f -delete 2>/dev/null || true
find node_modules -name "*.ts" -type f -not -name "*.d.ts" -delete 2>/dev/null || true
find node_modules -name "test" -type d -exec rm -rf {} + 2>/dev/null || true
find node_modules -name "tests" -type d -exec rm -rf {} + 2>/dev/null || true
find node_modules -name "*.map" -type f -delete 2>/dev/null || true
find node_modules -name "LICENSE*" -type f -delete 2>/dev/null || true
find node_modules -name "CHANGELOG*" -type f -delete 2>/dev/null || true

cd ../..

# 设置 Prisma 在 dist 目录
echo ""
echo "📋 Setting up Prisma in dist directory..."
mkdir -p dist/prisma
cp -r prisma/* dist/prisma/

# 在项目根目录生成 Prisma Client（只生成 Linux ARM64 版本）
echo ""
echo "🔧 Generating Prisma Client (linux-arm64 only)..."
PRISMA_CLI_BINARY_TARGETS=linux-arm64-openssl-3.0.x npx prisma generate --schema=./prisma/schema.prisma

# 复制生成的 Prisma Client 到 dist
echo ""
echo "📦 Copying Prisma Client to dist..."
mkdir -p dist/node_modules/@prisma
mkdir -p dist/node_modules/.prisma
cp -r node_modules/@prisma/client dist/node_modules/@prisma/
cp -r node_modules/.prisma/client dist/node_modules/.prisma/

# 显示构建统计信息
echo ""
echo "✅ Build complete!"
echo ""
echo "📊 Build summary:"
echo "  - Bundled Lambda code: ./dist/lambda.js ($(du -h dist/lambda.js | cut -f1))"
echo "  - Source map: ./dist/lambda.js.map ($(du -h dist/lambda.js.map | cut -f1))"
echo "  - Lambda Layer: ./layer/nodejs ($(du -sh layer/nodejs | cut -f1))"
if [ -d "dist/node_modules/@prisma/client" ]; then
    echo "  - Prisma Client: ./dist/node_modules/@prisma/client ($(du -sh dist/node_modules/@prisma/client | cut -f1))"
fi
echo ""
echo "📦 Total package size:"
DIST_SIZE=$(du -sh dist | cut -f1)
LAYER_SIZE=$(du -sh layer | cut -f1)
echo "  - dist/ directory: $DIST_SIZE"
echo "  - layer/ directory: $LAYER_SIZE"
echo ""
echo "🚀 Ready to deploy with: sam build && sam deploy"
