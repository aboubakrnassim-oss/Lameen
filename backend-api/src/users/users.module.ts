import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { UsersService } from './users.service';
import { UsersController } from './users.controller';
import { User } from './user.entity';
import { Job } from '../jobs/job.entity'; 

@Module({
  imports: [TypeOrmModule.forFeature([User, Job])], // On charge User et Job
  controllers: [UsersController],
  providers: [UsersService],
  exports: [UsersService], // On permet aux autres modules d'utiliser le Service User
})
export class UsersModule {}