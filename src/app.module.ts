import { Module } from '@nestjs/common';
import { AppController } from './app.controller';
import { AppService } from './app.service';
import { ItemsService } from './items/items.service';
import { UsersService } from './users/users.service';
import { DatabaseService } from './database/database.service';
@Module({
  imports: [],
  controllers: [AppController],
  providers: [AppService, ItemsService, UsersService, DatabaseService],
})
export class AppModule {}
