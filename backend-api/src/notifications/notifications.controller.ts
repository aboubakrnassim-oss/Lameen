import { Controller, Get, Param, Patch } from '@nestjs/common';
import { NotificationsService } from './notifications.service';

@Controller('notifications')
export class NotificationsController {
  constructor(private readonly notifService: NotificationsService) {}

  // GET /notifications/5 -> Récupère les notifs de l'utilisateur ID 5
  @Get(':userId')
  findAll(@Param('userId') userId: string) {
    return this.notifService.findAllForUser(+userId);
  }

  // PATCH /notifications/10/read -> Marque la notif ID 10 comme lue
  @Patch(':id/read')
  markAsRead(@Param('id') id: string) {
    return this.notifService.markAsRead(+id);
  }
}