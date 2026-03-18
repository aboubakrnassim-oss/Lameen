import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Ad } from './ad.entity';
import * as fs from 'fs'; // ✅ Ajouté pour la suppression physique
import * as path from 'path'; // ✅ Ajouté pour la gestion des chemins

@Injectable()
export class AdsService {
  constructor(
    @InjectRepository(Ad)
    private adsRepository: Repository<Ad>,
  ) {}

  // ✅ RÉCUPÉRATION FILTRÉE (Optimisée pour le marché marocain)
  async findFiltered(role?: string, specialty?: string, type: string = 'GENERAL') {
    const query = this.adsRepository.createQueryBuilder('ad');

    query.where('ad.adType = :type', { type });

    // Filtrage par rôle (Artisan, Client ou TOUS)
    if (role) {
      query.andWhere('(ad.targetRole = :role OR ad.targetRole = \'ALL\')', { role });
    }

    // Filtrage par spécialité (ex: Plomberie) pour un ciblage précis
    if (specialty) {
      query.andWhere('(ad.targetSpecialty = :specialty OR ad.targetSpecialty IS NULL)', { specialty });
    }

    return query.orderBy('ad.createdAt', 'DESC').getMany();
  }

  // ✅ CRÉATION D'UNE CAMPAGNE
  async create(data: any, filename: string) {
    const newAd = this.adsRepository.create({
      ...data,
      imageUrl: filename,
    });
    return this.adsRepository.save(newAd);
  }

  // ✅ SUPPRESSION COMPLÈTE (Base de données + Fichier physique)
  async remove(id: number) {
    const ad = await this.adsRepository.findOneBy({ id });
    if (!ad) throw new NotFoundException('Publicité introuvable');

    // 1. Suppression physique de l'image dans /uploads/ads
    const filePath = path.join(process.cwd(), 'uploads', 'ads', ad.imageUrl);
    if (fs.existsSync(filePath)) {
      try {
        fs.unlinkSync(filePath);
        console.log(`[ADS] Bannière supprimée : ${ad.imageUrl}`);
      } catch (err) {
        console.error(`[ADS] Erreur suppression fichier : ${err}`);
      }
    }

    // 2. Suppression de l'entrée en base de données
    return this.adsRepository.delete(id);
  }
}