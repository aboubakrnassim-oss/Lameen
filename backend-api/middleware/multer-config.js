// middleware/multer-config.js
const multer = require('multer');
const path = require('path');
const fs = require('fs');

// Création du dossier s'il n'existe pas
const uploadDir = 'uploads/verification_docs';
if (!fs.existsSync(uploadDir)){
    fs.mkdirSync(uploadDir, { recursive: true });
}

const storage = multer.diskStorage({
  destination: (req, file, callback) => {
    callback(null, uploadDir);
  },
  filename: (req, file, callback) => {
    // Nom propre : user_ID_TYPE_TIMESTAMP.ext
    // Ex: user_12_cin_recto_17098822.jpg
    const name = file.fieldname; 
    const userId = req.body.userId || 'unknown';
    const extension = path.extname(file.originalname);
    callback(null, `user_${userId}_${name}_${Date.now()}${extension}`);
  }
});

const fileFilter = (req, file, callback) => {
  // Accepter Images et PDF
  const allowedTypes = /jpeg|jpg|png|pdf/;
  const extname = allowedTypes.test(path.extname(file.originalname).toLowerCase());
  const mimetype = allowedTypes.test(file.mimetype);

  if (extname && mimetype) {
    return callback(null, true);
  } else {
    callback(new Error('Format de fichier non supporté (Images et PDF uniquement)'));
  }
};

// Limite de taille : 5MB par fichier
module.exports = multer({ 
  storage: storage,
  limits: { fileSize: 5 * 1024 * 1024 }, 
  fileFilter: fileFilter 
});