import { diskStorage } from 'multer';
import { extname } from 'path';
import * as fs from 'fs';

// ✅ Fonction dynamique : elle prend en paramètre le nom du sous-dossier souhaité
export const getStorageConfig = (folderName: string) => {
  return {
    storage: diskStorage({
      destination: (req, file, callback) => {
        const folderPath = `./uploads/${folderName}`;
        
        // Sécurité & Praticabilité : Création automatique du dossier s'il n'existe pas
        if (!fs.existsSync(folderPath)) {
          fs.mkdirSync(folderPath, { recursive: true });
        }
        
        callback(null, folderPath);
      },
      filename: (req, file, callback) => {
        const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
        const ext = extname(file.originalname);
        // Ajout du préfixe dynamique (ex: photo-12345.jpg, docCin-12345.jpg)
        callback(null, `${file.fieldname}-${uniqueSuffix}${ext}`);
      },
    }),
  };
};