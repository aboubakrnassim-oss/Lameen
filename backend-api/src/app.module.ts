import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { ServeStaticModule } from '@nestjs/serve-static';
import { join } from 'path';
import { UsersModule } from './users/users.module';
import { JobsModule } from './jobs/jobs.module';
import { NotificationsModule } from './notifications/notifications.module';
import { ReviewsModule } from './reviews/reviews.module';
import { QuotesModule } from './quotes/quotes.module';

// Entités
import { User } from './users/user.entity';
import { Job } from './jobs/job.entity';
import { Notification } from './notifications/notification.entity';
import { Review } from './reviews/review.entity';
import { Quote } from './quotes/quote.entity';

@Module({
  imports: [
    ServeStaticModule.forRoot({
      // ✅ Modification 1 : Utilisation de process.cwd() pour sécuriser le chemin du dossier uploads
      rootPath: join(process.cwd(), 'uploads'),
      serveRoot: '/uploads',
      // ✅ AJOUT ICI : On interdit au serveur de chercher une page web (index.html)
      // Il se contentera de distribuer les images.
      serveStaticOptions: {
        index: false,
    }
  }),
    TypeOrmModule.forRoot({
      type: 'postgres',
      host: 'localhost',
      port: 5432,
      username: 'postgres',
      // 👇 REMPLACEZ 'password' CI-DESSOUS PAR VOTRE VRAI MOT DE PASSE (ex: 'root', '123456', 'admin')
      password: 'Ushimata@1980',
      database: 'lamine_db',
      entities: [User, Job, Notification, Review, Quote],
      synchronize: true,
      // ✅ Modification 2 : false pour empêcher la destruction automatique de la base de données
      dropSchema: false,
    }),
    UsersModule,
    JobsModule,
    NotificationsModule,
    ReviewsModule,
    QuotesModule,
  ],
})
export class AppModule {}