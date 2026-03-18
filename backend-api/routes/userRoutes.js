// routes/userRoutes.js
const express = require('express');
const router = express.Router();
const userCtrl = require('../controllers/userController');
const multerConfig = require('../middleware/multer-config');

// Définition des champs attendus (Mixte Particulier/Société)
const verificationUpload = multerConfig.fields([
  // Particulier
  { name: 'doc_selfie', maxCount: 1 },
  { name: 'doc_cin_recto', maxCount: 1 },
  { name: 'doc_cin_verso', maxCount: 1 },
  { name: 'doc_workshop', maxCount: 1 },
  // Société
  { name: 'doc_model7', maxCount: 1 },
  { name: 'doc_statutes', maxCount: 1 },
  { name: 'doc_tax', maxCount: 1 },
  { name: 'doc_hq', maxCount: 1 }
]);

// La route POST
router.post('/verify-request', verificationUpload, userCtrl.verifyRequest);

module.exports = router;