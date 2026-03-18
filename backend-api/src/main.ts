import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { NestExpressApplication } from '@nestjs/platform-express'; // 👈 IMPORT
import { join } from 'path';

async function bootstrap() {
  // Ajoutez <NestExpressApplication> ici 👇
  const app = await NestFactory.create<NestExpressApplication>(AppModule);
  
  app.enableCors(); // Autoriser les requêtes du mobile

  // 👇 RENDRE LE DOSSIER UPLOADS PUBLIC
  app.useStaticAssets(join(__dirname, '..', 'uploads'), {
    prefix: '/uploads/',
  });

  await app.listen(3000);
}
bootstrap();