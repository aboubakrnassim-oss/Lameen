import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AdsController } from './ads.controller';
import { AdsService } from './ads.service';
import { Ad } from './ad.entity';

@Module({
  // On enregistre l'entité Ad pour que TypeORM puisse créer la table 'ads'
  imports: [TypeOrmModule.forFeature([Ad])],
  controllers: [AdsController],
  providers: [AdsService],
  // On exporte le service au cas où un autre module (ex: Users) en aurait besoin
  exports: [AdsService],
})
export class AdsModule {}