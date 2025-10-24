const path = require('path');
const webpack = require('webpack');
const nodeExternals = require('webpack-node-externals');
const TerserPlugin = require('terser-webpack-plugin');

module.exports = {
  entry: './src/lambda.ts',
  target: 'node',
  mode: 'production',
  devtool: 'source-map',

  externals: [
    // 只排除特定的外部依赖
    ({ request }, callback) => {
      // 排除 Prisma Client（在 Layer 中）
      if (/^@prisma\/client/.test(request) || /^\.prisma\/client/.test(request)) {
        return callback(null, `commonjs ${request}`);
      }
      // 排除 @vendia/serverless-express（在 Layer 中）
      if (/^@vendia\/serverless-express/.test(request)) {
        return callback(null, `commonjs ${request}`);
      }
      // 其他所有依赖都打包
      callback();
    },
  ],

  module: {
    rules: [
      {
        test: /\.ts$/,
        use: {
          loader: 'ts-loader',
          options: {
            transpileOnly: true,
            configFile: 'tsconfig.json',
          },
        },
        exclude: /node_modules/,
      },
    ],
  },

  resolve: {
    extensions: ['.ts', '.js'],
    alias: {
      '@': path.resolve(__dirname, 'src'),
    },
  },

  output: {
    path: path.resolve(__dirname, 'dist'),
    filename: 'lambda.js',
    libraryTarget: 'commonjs2',
    clean: true,
  },

  optimization: {
    minimize: true,
    minimizer: [
      new TerserPlugin({
        terserOptions: {
          keep_classnames: true,
          keep_fnames: true,
          compress: {
            drop_console: false,
          },
        },
      }),
    ],
  },

  plugins: [
    new webpack.DefinePlugin({
      'process.env.NODE_ENV': JSON.stringify('production'),
    }),
    // 忽略可选的 NestJS 模块
    new webpack.IgnorePlugin({
      checkResource(resource) {
        const lazyImports = [
          '@nestjs/microservices',
          '@nestjs/microservices/microservices-module',
          '@nestjs/websockets/socket-module',
          '@nestjs/platform-socket.io',
          'cache-manager',
          'class-transformer',
          'class-validator',
        ];
        if (!lazyImports.includes(resource)) {
          return false;
        }
        try {
          require.resolve(resource);
        } catch (err) {
          return true;
        }
        return false;
      },
    }),
  ],

  stats: {
    warningsFilter: [
      /Critical dependency: the request of a dependency is an expression/,
      /node_modules/,
    ],
  },
};
