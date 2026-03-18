import {
  WebSocketGateway,
  SubscribeMessage,
  MessageBody,
  WebSocketServer,
  ConnectedSocket,
  OnGatewayConnection,
  OnGatewayDisconnect,
} from '@nestjs/websockets';
import { Server, Socket } from 'socket.io';
import { JobsService } from '../jobs/jobs.service';

@WebSocketGateway({
  cors: {
    origin: '*', // Permet les connexions depuis l'app Flutter
  },
})
export class ChatGateway implements OnGatewayConnection, OnGatewayDisconnect {
  @WebSocketServer()
  server: Server;

  // Map pour suivre quel utilisateur est lié à quel Socket ID
  private activeConnections = new Map<string, string>();

  constructor(private readonly jobsService: JobsService) {}

  handleConnection(client: Socket) {
    const userId = client.handshake.query.userId as string;
    if (userId) {
      this.activeConnections.set(userId, client.id);
      console.log(`Utilisateur ${userId} connecté via Socket ${client.id}`);
    }
  }

  handleDisconnect(client: Socket) {
    // Supprimer la connexion lors de la déconnexion
    for (const [userId, socketId] of this.activeConnections.entries()) {
      if (socketId === client.id) {
        this.activeConnections.delete(userId);
        console.log(`Utilisateur ${userId} déconnecté`);
        break;
      }
    }
  }

  // ✅ ENVOI DE MESSAGE
  @SubscribeMessage('sendMessage')
  async handleMessage(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: {
      senderId: number;
      receiverId: number;
      content: string;
      type: string;
      mediaUrl?: string;
      jobId?: number;
    },
  ) {
    const payload = {
      ...data,
      createdAt: new Date(),
    };

    // 1. Envoyer au destinataire s'il est en ligne
    const receiverSocketId = this.activeConnections.get(
      data.receiverId.toString(),
    );
    if (receiverSocketId) {
      this.server.to(receiverSocketId).emit('receiveMessage', payload);
    }

    // 2. Confirmer l'envoi à l'expéditeur (pour affichage immédiat)
    client.emit('messageSent', payload);

    // Note: Plus tard, nous injecterons le service pour sauvegarder en BDD ici
    return payload;
  }

  // ✅ ACCUSÉ DE LECTURE
  @SubscribeMessage('markAsRead')
  handleMarkAsRead(
    @MessageBody() data: { messageId: number; senderId: number },
  ) {
    const senderSocketId = this.activeConnections.get(data.senderId.toString());
    if (senderSocketId) {
      this.server
        .to(senderSocketId)
        .emit('messageRead', { messageId: data.messageId });
    }
  }

  // ✅ MISE À JOUR DE POSITION EN TEMPS RÉEL DE L'ARTISAN
  @SubscribeMessage('updateLocation')
  async handleUpdateLocation(
    @MessageBody()
    data: {
      artisanId: number;
      jobId: number;
      lat: number;
      lng: number;
    },
  ) {
    try {
      const job = await this.jobsService.findOne(data.jobId);
      if (!job || !job.client) {
        return;
      }

      const clientId = job.client.id;
      const clientSocketId = this.activeConnections.get(clientId.toString());

      if (clientSocketId) {
        this.server.to(clientSocketId).emit('locationUpdate', {
          jobId: data.jobId,
          artisanId: data.artisanId,
          lat: data.lat,
          lng: data.lng,
        });
      }
    } catch (e) {
      console.error('Erreur updateLocation:', e);
    }
  }
}