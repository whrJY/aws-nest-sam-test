import { Injectable } from '@nestjs/common';
import { DatabaseService } from '../database/database.service';

export interface CreateItemDto {
  title: string;
  description?: string;
}

@Injectable()
export class ItemsService {
  constructor(private prisma: DatabaseService) {}

  async createItem(userId: string, data: CreateItemDto) {
    // 首先验证用户是否存在
    const userExists = await this.prisma.metaUser.findUnique({
      where: { id: userId },
    });
    console.log('userExists', userExists, userId);
    if (!userExists) {
      throw new Error('User not found');
    }
    return this.prisma.item.create({
      data: {
        ...data,
        userId,
      },
    });
  }

  async getUserItems(userId: string) {
    return this.prisma.item.findMany({
      where: { userId },
      orderBy: { createdAt: 'desc' },
    });
  }

  async deleteItem(id: string, userId: string) {
    return this.prisma.item.deleteMany({
      where: {
        id,
        userId,
      },
    });
  }
}
