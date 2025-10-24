import { Injectable, OnModuleInit } from '@nestjs/common';
import { PrismaClient } from '@prisma/client';

@Injectable()
export class DatabaseService extends PrismaClient implements OnModuleInit {
  async onModuleInit() {
    try {
      console.log('Attempting to connect to database...');
      // 打印连接URL（注意不要在生产环境中打印密码）
      const url = process.env.DATABASE_URL;
      if (url) {
        const maskedUrl = url.replace(/:(.+?)@/, ':***@'); // 隐藏密码
        console.log('Connecting to:', maskedUrl);
      }
      await this.$connect();
      console.log('Successfully connected to database');
    } catch (error) {
      console.error('Database connection error:', error);
      console.error('Connection details:');
      console.error('- Host: db.tryarlclioxtowovfhtg.supabase.co');
      console.error('- Port: 5432');
      console.error('- Check your DATABASE_URL in .env file');
      throw error;
    }
  }
}
