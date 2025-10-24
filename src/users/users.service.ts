import { Injectable } from '@nestjs/common';
import { DatabaseService } from '../database/database.service';

export interface MetaUser {
  address: string;
  signStr?: string;
  id: string;
}
@Injectable()
export class UsersService {
  constructor(private prisma: DatabaseService) {}

  async loginMetaUserInfo(
    address: string,
    signStr?: string,
  ): Promise<MetaUser> {
    try {
      // 使用 upsert 来处理重复记录的情况
      const user = await this.prisma.metaUser.upsert({
        where: {
          address,
        },
        update: {
          address,
          signStr: signStr || '',
        },
        create: {
          address,
          signStr: signStr || '',
        },
      });
      return {
        address,
        signStr,
        id: user.id,
      };
    } catch (error) {
      throw new Error('Failed to fetch GitHub user info: ' + error);
    }
  }
}
