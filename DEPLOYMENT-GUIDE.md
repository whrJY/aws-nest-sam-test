# NestJS + AWS Lambda 部署指南

## 项目概述

这是一个基于 NestJS 框架的 Serverless 应用，使用 Webpack 5 打包并部署到 AWS Lambda。项目集成了 Prisma ORM 连接 Supabase PostgreSQL 数据库，提供 RESTful API 和静态网站托管。

### 技术栈

- **后端框架**: NestJS 11.x
- **打包工具**: Webpack 5
- **数据库 ORM**: Prisma 6.x
- **数据库**: Supabase PostgreSQL
- **部署平台**: AWS Lambda + API Gateway
- **静态托管**: AWS S3
- **部署工具**: AWS SAM CLI

## 项目架构

```
my-nestjs-project/
├── src/                      # 源代码
│   ├── app.module.ts        # 主模块
│   ├── lambda.ts            # Lambda 入口文件
│   ├── users/               # 用户模块
│   ├── items/               # Items 模块
│   └── database/            # 数据库服务
├── prisma/                  # Prisma 配置
│   └── schema.prisma        # 数据库模型
├── public/                  # 静态文件
│   └── index.html          # 前端页面
├── dist/                    # 编译输出（Lambda 函数代码）
├── layer/                   # Lambda Layer（外部依赖）
├── webpack.config.js        # Webpack 配置
├── template.yaml            # AWS SAM 模板
├── build.sh                 # 构建脚本
├── deploy.sh                # 部署脚本
└── samconfig.toml          # SAM CLI 配置
```

## 核心特性

### 1. Webpack 5 打包优化

**配置文件**: `webpack.config.js`

```javascript
module.exports = {
  entry: './src/lambda.ts',
  target: 'node',
  mode: 'production',
  devtool: 'source-map',

  // 只排除特定外部依赖
  externals: [
    // 排除 Prisma Client（在 dist 中）
    // 排除 @vendia/serverless-express（在 Layer 中）
  ],

  output: {
    path: path.resolve(__dirname, 'dist'),
    filename: 'lambda.js',
    libraryTarget: 'commonjs2',
  }
}
```

**优化策略**:
- 使用 `terser-webpack-plugin` 压缩代码
- 保留类名和函数名（NestJS 依赖反射）
- 生成 source map 便于调试
- 最终打包大小: ~2.4MB

### 2. Prisma 跨平台二进制文件配置

**问题**: macOS 本地开发环境生成的 Prisma Client 无法在 AWS Lambda (Linux ARM64) 上运行

**解决方案**:

1. 修改 `prisma/schema.prisma`:
```prisma
generator client {
  provider      = "prisma-client-js"
  binaryTargets = ["linux-arm64-openssl-3.0.x"]
}
```

2. 在构建脚本中生成 Linux ARM64 二进制:
```bash
PRISMA_CLI_BINARY_TARGETS=linux-arm64-openssl-3.0.x npx prisma generate
```

3. 将 Prisma Client 放在 `dist/` 目录而非 Layer 中，避免大小限制

### 3. Lambda Layer 架构

**策略**:
- Layer 只包含轻量级外部依赖 (`@vendia/serverless-express`)
- Prisma Client 打包到 Lambda 函数代码中
- Layer 大小: 320KB
- 避免 SAM CLI 忽略 `.prisma` 目录的问题

## 部署流程

### 前置要求

1. **Node.js**: v20.x
2. **AWS CLI**: 配置好 AWS 凭证
3. **AWS SAM CLI**: 用于部署
4. **Supabase 账号**: 获取 PostgreSQL 连接字符串

### 环境配置

1. 安装依赖:
```bash
npm install
```

2. 配置数据库连接:
创建 `.env` 文件:
```env
DATABASE_URL="postgresql://user:password@host:port/database"
```

3. 生成 Prisma Client:
```bash
npx prisma generate
```

### 构建项目

运行构建脚本:
```bash
./build.sh
```

构建脚本执行步骤:
1. 使用 Webpack 5 打包 TypeScript 代码
2. 创建轻量级 Lambda Layer
3. 生成 Linux ARM64 版本的 Prisma Client
4. 复制 Prisma Client 到 dist 目录
5. 显示构建统计信息

**构建输出**:
```
✅ Build complete!

📊 Build summary:
  - Bundled Lambda code: ./dist/lambda.js (2.4M)
  - Source map: ./dist/lambda.js.map (4.2M)
  - Lambda Layer: ./layer/nodejs (320K)
  - Prisma Client: ./dist/node_modules/@prisma/client (73M)

📦 Total package size:
  - dist/ directory: 97M
  - layer/ directory: 320K
```

### 部署到 AWS

#### 首次部署

```bash
./deploy.sh my-nestjs-app
```

在引导模式中输入:
- **Stack Name**: my-nestjs-app
- **AWS Region**: us-east-1 (或其他区域)
- **DatabaseUrl**: Supabase PostgreSQL 连接字符串

#### 后续更新

```bash
./deploy.sh my-nestjs-app
```

或分步执行:
```bash
# 1. 构建
./build.sh

# 2. SAM 构建
sam build

# 3. 部署
sam deploy --stack-name my-nestjs-app
```

### 上传静态文件

```bash
aws s3 sync ./public s3://my-nestjs-app-static-website/ --cache-control "public, max-age=300"
```

## 部署问题及解决方案

### 问题 1: Lambda Layer 超过大小限制

**错误信息**:
```
Unzipped size must be smaller than 262144000 bytes (250MB)
```

**原因**:
- 初始方案将 Prisma Client (73MB) 和所有依赖打包到 Layer
- Layer 解压后超过 250MB 限制

**解决方案**:
1. 将 Prisma Client 从 Layer 移到 Lambda 函数代码（dist 目录）
2. Layer 只保留轻量级依赖
3. 最终 dist 目录: 97MB，Layer: 320KB

### 问题 2: Prisma Client 找不到二进制文件

**错误信息**:
```
Prisma Client could not locate the Query Engine for runtime "linux-arm64-openssl-3.0.x"
This happened because Prisma Client was generated for "darwin-arm64"
```

**原因**:
- 本地 macOS 环境生成的 Prisma Client 包含 darwin-arm64 二进制
- AWS Lambda 运行在 linux-arm64 环境

**解决方案**:
1. 修改 `prisma/schema.prisma` 指定 `binaryTargets`
2. 使用环境变量生成指定平台的二进制:
```bash
PRISMA_CLI_BINARY_TARGETS=linux-arm64-openssl-3.0.x npx prisma generate
```
3. 验证二进制文件类型:
```bash
file dist/node_modules/.prisma/client/libquery_engine-*.so.node
# 输出: ELF 64-bit LSB shared object, ARM aarch64
```

### 问题 3: SAM 忽略 .prisma 目录

**原因**:
- SAM CLI 默认忽略以 `.` 开头的目录
- `.prisma/client` 目录包含必需的 Prisma 二进制文件

**尝试方案 1**: 创建 `.awssamignore` 文件
```
!.prisma
!node_modules/.prisma
```
结果: 仍然被忽略

**最终方案**:
- 将 Prisma Client 放在 `dist/node_modules/@prisma/client` 和 `dist/node_modules/.prisma/client`
- 不依赖 Layer，直接打包到 Lambda 函数代码中

### 问题 4: Lambda 函数超过 250MB 解压大小限制

**原因**:
- 最初在 dist 目录同时安装了 `@prisma/client` 和 `prisma` CLI
- prisma CLI 包含大量开发工具（65MB）
- 总大小达到 278MB

**解决方案**:
1. 在项目根目录生成 Prisma Client
2. 只复制 `@prisma/client` 到 dist，不安装 `prisma` CLI
3. 最终 dist 目录: 97MB（满足限制）

### 问题 5: SSL 上传超时

**错误信息**:
```
SSL validation failed for https://...
EOF occurred in violation of protocol (_ssl.c:1129)
```

**原因**:
- 大文件上传（100MB+）时间过长
- 网络不稳定导致连接中断

**解决方案**:
1. 优化打包大小（从 278MB 降到 97MB）
2. 重试部署命令
3. 使用 `samconfig.toml` 保存配置，避免重复输入参数

### 问题 6: CloudFormation 栈处于 ROLLBACK_COMPLETE 状态

**错误信息**:
```
Stack is in ROLLBACK_COMPLETE state and can not be updated
```

**原因**:
- 之前的部署失败导致栈回滚
- CloudFormation 栈无法从 ROLLBACK_COMPLETE 状态更新

**解决方案**:
```bash
# 删除失败的栈
aws cloudformation delete-stack --stack-name my-nestjs-app

# 等待删除完成
aws cloudformation wait stack-delete-complete --stack-name my-nestjs-app

# 重新部署
sam deploy --stack-name my-nestjs-app
```

### 问题 7: 删除栈失败 - S3 存储桶不为空

**错误信息**:
```
The following resource(s) failed to delete: [StaticWebsiteBucket]
```

**解决方案**:
```bash
# 清空并删除 S3 存储桶
aws s3 rm s3://my-nestjs-app-static-website --recursive
aws s3 rb s3://my-nestjs-app-static-website --force

# 然后删除栈
aws cloudformation delete-stack --stack-name my-nestjs-app
```

## 部署结果

### API 端点

**Base URL**: `https://3hp5m6v3xc.execute-api.us-east-1.amazonaws.com/dev`

**可用路由**:
- `GET /api` - 健康检查
- `POST /api/meta/login` - 用户登录
- `GET /api/items` - 获取所有 items
- `POST /api/items` - 创建 item
- `DELETE /api/items/:id` - 删除 item

### 静态网站

**S3 Website URL**: http://my-nestjs-app-static-website.s3-website-us-east-1.amazonaws.com

**自动环境检测**:
- 本地开发: 使用 `http://localhost:3001`
- 生产环境: 使用 AWS API Gateway endpoint

### Lambda 配置

- **Runtime**: Node.js 20.x
- **Architecture**: ARM64
- **Memory**: 3008 MB
- **Timeout**: 30 秒
- **函数大小**: 97MB (解压后 ~180MB)
- **Layer 大小**: 320KB

### 数据库连接

- **类型**: PostgreSQL (Supabase)
- **连接方式**: Connection pooling
- **ORM**: Prisma
- **状态**: ✅ 成功连接

## 本地开发

### 启动开发服务器

```bash
npm run start:dev
```

访问: http://localhost:3000

### 本地测试 Lambda 函数

```bash
sam local start-api --port 3001
```

访问: http://localhost:3001

### 数据库迁移

```bash
# 创建迁移
npx prisma migrate dev --name init

# 应用迁移
npx prisma migrate deploy

# 生成 Prisma Client
npx prisma generate
```

### 查看数据库

```bash
npx prisma studio
```

## 监控和日志

### 查看 Lambda 日志

```bash
# 实时查看日志
sam logs --stack-name my-nestjs-app --tail

# 查看最近 5 分钟日志
aws logs tail "/aws/lambda/my-nestjs-app-NestjsFunction-xxx" --since 5m
```

### CloudWatch Logs

在 AWS Console 中查看:
1. 进入 CloudWatch
2. 选择 Log groups
3. 找到 `/aws/lambda/my-nestjs-app-NestjsFunction-xxx`

## 清理资源

### 删除整个栈

```bash
# 删除 CloudFormation 栈（会删除 Lambda、API Gateway 等）
sam delete --stack-name my-nestjs-app

# 如果 S3 存储桶不为空，需要先清空
aws s3 rm s3://my-nestjs-app-static-website --recursive
aws s3 rb s3://my-nestjs-app-static-website --force
```

## 成本估算

### AWS 免费套餐

- **Lambda**: 每月 100 万次请求，400,000 GB-秒计算时间
- **API Gateway**: 每月 100 万次 API 调用
- **S3**: 5GB 存储，20,000 次 GET 请求
- **CloudWatch Logs**: 5GB 日志存储

### 预估月成本（超出免费套餐后）

假设每月 100 万次请求:
- Lambda: $0.20 (ARM64 定价更低)
- API Gateway: $3.50
- S3: $0.12 (假设 1GB 存储)
- 总计: **约 $4/月**

## 最佳实践

### 1. 环境变量管理

不要在代码中硬编码敏感信息，使用 AWS Secrets Manager 或 Parameter Store:

```typescript
// 从环境变量读取
const dbUrl = process.env.DATABASE_URL;
```

### 2. API 版本控制

在路由前缀中包含版本号:

```typescript
@Controller('api/v1')
export class AppController {}
```

### 3. 错误处理

实现全局异常过滤器:

```typescript
@Catch()
export class AllExceptionsFilter implements ExceptionFilter {
  catch(exception: unknown, host: ArgumentsHost) {
    // 统一错误处理
  }
}
```

### 4. 性能优化

- 使用连接池（Prisma 已默认配置）
- 实现缓存层（Redis/ElastiCache）
- 配置 Lambda 预留并发避免冷启动

### 5. 安全性

- 启用 API Gateway 请求验证
- 实现 JWT 认证
- 使用 HTTPS（API Gateway 默认）
- 配置 CORS 策略
- 定期更新依赖包

## 故障排查

### Lambda 函数返回 5xx 错误

1. 查看 CloudWatch Logs
2. 检查数据库连接
3. 验证环境变量配置
4. 确认 Prisma Client 二进制文件正确

### 静态网站无法访问

1. 检查 S3 存储桶是否有文件
2. 验证存储桶策略（公开读取）
3. 确认 Website hosting 已启用

### 数据库连接失败

1. 验证 DATABASE_URL 格式
2. 检查 Supabase 防火墙规则
3. 确认连接池配置（`?pgbouncer=true`）

## 相关资源

- [NestJS 官方文档](https://docs.nestjs.com/)
- [AWS Lambda 文档](https://docs.aws.amazon.com/lambda/)
- [AWS SAM 文档](https://docs.aws.amazon.com/serverless-application-model/)
- [Prisma 文档](https://www.prisma.io/docs/)
- [Webpack 文档](https://webpack.js.org/)

## 版本信息

- Node.js: 20.x
- NestJS: 11.0.1
- Prisma: 6.16.2
- Webpack: 5.102.1
- AWS SAM CLI: 最新版本

## 许可证

MIT License

---

**最后更新**: 2025-10-15
**维护者**: 您的名字
**项目状态**: 生产就绪 ✅
