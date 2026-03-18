import { 
  Controller, 
  Get, 
  Post, 
  Delete, 
  Body, 
  Query, 
  UseInterceptors, 
  UploadedFile, 
  Param 
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { AdsService } from './ads.service';
import { diskStorage } from 'multer';
import { extname } from 'path';

@Controller('ads')
export class AdsController {
  constructor(private readonly adsService: AdsService) {}

  // ✅ RÉCUPÉRATION FILTRÉE
  // Permet d'afficher des pubs ciblées (ex: uniquement pour les plombiers à Casablanca)
  @Get()
  getAds(
    @Query('role') role?: string,
    @Query('specialty') specialty?: string,
    @Query('type') type?: string,
  ) {
    return this.adsService.findFiltered(role, specialty, type);
  }

  // ✅ CRÉATION AVEC UPLOAD
  @Post()
  @UseInterceptors(FileInterceptor('file', {
    storage: diskStorage({
      destination: './uploads/ads',
      filename: (req, file, cb) => {
        // Génération d'un nom unique pour éviter les conflits sur le serveur
        const randomName = Array(32)
          .fill(null)
          .map(() => (Math.round(Math.random() * 16)).toString(16))
          .join('');
        return cb(null, `${randomName}${extname(file.originalname)}`);
      },
    }),
  }))
  createAd(@UploadedFile() file: Express.Multer.File, @Body() body: any) {
    // On passe le corps de la requête et le nom du fichier au service
    return this.adsService.create(body, file.filename);
  }

  // ✅ SUPPRESSION
  @Delete(':id')
  remove(@Param('id') id: string) {
    return this.adsService.remove(+id);
  }
}