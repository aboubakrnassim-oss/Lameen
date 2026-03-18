import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Notification } from './notification.entity';
import { User } from '../users/user.entity';

@Injectable()
export class NotificationsService {
  constructor(
    @InjectRepository(Notification)
    private notifRepo: Repository<Notification>,
  ) {}

  async create(user: User, title: string, message: string): Promise<Notification> {
    const notif = this.notifRepo.create({
      title,
      message,
      user,
      isRead: false,
    });
    return this.notifRepo.save(notif);
  }

  async findAllForUser(userId: number): Promise<Notification[]> {
    return this.notifRepo.find({
      where: { user: { id: userId } },
      order: { createdAt: 'DESC' },
    });
  }

  async markAsRead(id: number): Promise<void> {
    await this.notifRepo.update(id, { isRead: true });
  }
}