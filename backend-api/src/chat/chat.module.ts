import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { ChatController } from './chat.controller';
import { ChatGateway } from './chat.gateway';
import { Message } from './message.entity';
import { JobsModule } from '../jobs/jobs.module';

@Module({
  imports: [
    // ✅ On enregistre l'entité Message pour qu'elle soit créée en BDD
    TypeOrmModule.forFeature([Message]),
    JobsModule,
  ],
  controllers: [
    // ✅ On expose les routes d'upload de médias
    ChatController,
  ],
  providers: [
    // ✅ On active la Gateway pour le temps réel (Socket.io)
    ChatGateway,
  ],
  exports: [
    // Permet d'injecter la logique de chat dans d'autres modules si besoin
    TypeOrmModule,
  ],
})
export class ChatModule {}