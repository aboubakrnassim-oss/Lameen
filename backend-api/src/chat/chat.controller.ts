import { 
  Controller, 
  Post, 
  UseInterceptors, 
  UploadedFile, 
  Get, 
  Param
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { extname } from 'path';

@Controller('chat')
export class ChatController {
  
  // ✅ ROUTE POUR UPLOADER LES MÉDIAS DU CHAT
  @Post('upload')
  @UseInterceptors(
    FileInterceptor('file', {
      storage: diskStorage({
        destination: './uploads/chat',
        filename: (req, file, cb) => {
          const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
          return cb(null, `${uniqueSuffix}${extname(file.originalname)}`);
        },
      }),
      fileFilter: (req, file, cb) => {
        if (file.mimetype.match(/\/(jpg|jpeg|png|gif|mp4|mpeg|quicktime|x-aac|aac|amr|wav|ogg)$/)) {
          cb(null, true);
        } else {
          cb(new Error('Format de fichier non supporté'), false);
        }
      },
    }),
  )
  // ✅ Utilisation de Express.Multer.File sans import direct de 'Express'
  uploadFile(@UploadedFile() file: any) {
    return {
      filename: file.filename,
      url: `/uploads/chat/${file.filename}`,
      mimetype: file.mimetype,
    };
  }
}