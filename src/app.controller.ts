import {
  Controller,
  Get,
  Post,
  Delete,
  Body,
  Param,
  Headers,
  UnauthorizedException,
  ValidationPipe,
  UsePipes,
} from '@nestjs/common';
import { IsNotEmpty, IsOptional, IsString } from 'class-validator';
import { UsersService } from './users/users.service';
import { ItemsService } from './items/items.service';
import { MetaUser } from '@prisma/client';

class CreateItemDto {
  @IsString()
  @IsNotEmpty()
  title: string;

  @IsString()
  @IsOptional()
  description?: string;
}
class CreateUsermDto {
  @IsString()
  @IsNotEmpty()
  address: string;

  @IsString()
  @IsOptional()
  signStr?: string;
}
@Controller('api')
export class AppController {
  constructor(
    private usersService: UsersService,
    private itemsService: ItemsService,
  ) {}

  @Get()
  getHello(): string {
    return 'Hello World! NestJS API is running.';
  }

  @Post('meta/login')
  async getGithubUser(
    @Body() createUserDto: CreateUsermDto,
  ): Promise<MetaUser> {
    const data = await this.usersService.loginMetaUserInfo(
      createUserDto.address,
      createUserDto.signStr,
    );
    return data as MetaUser;
  }

  @Get('items')
  async getItems(@Headers('user-id') userId: string) {
    if (!userId) {
      throw new UnauthorizedException('User ID required in headers');
    }
    return this.itemsService.getUserItems(userId);
  }

  @Post('items')
  @UsePipes(new ValidationPipe())
  async createItem(
    @Headers('user-id') userId: string,
    @Body() createItemDto: CreateItemDto,
  ) {
    if (!userId) {
      throw new UnauthorizedException('User ID required in headers');
    }
    return this.itemsService.createItem(userId, createItemDto);
  }

  @Delete('items/:id')
  async deleteItem(
    @Headers('user-id') userId: string,
    @Param('id') id: string,
  ) {
    if (!userId) {
      throw new UnauthorizedException('User ID required in headers');
    }
    return this.itemsService.deleteItem(id, userId);
  }
}
