// update_db.js
const sqlite3 = require('sqlite3').verbose();
const path = require('path');

// ⚠️ Assurez-vous que le nom du fichier correspond à votre base de données actuelle
// Souvent c'est 'database.sqlite' ou 'db.sqlite' ou 'database.db'
const dbPath = path.resolve(__dirname, 'database.sqlite'); 

const db = new sqlite3.Database(dbPath, (err) => {
  if (err) {
    console.error('Erreur ouverture DB:', err.message);
  } else {
    console.log('Connecté à la base de données SQLite.');
  }
});

const columnsToAdd = [
  "ALTER TABLE users ADD COLUMN verificationStatus TEXT DEFAULT 'NONE'",
  
  // Documents Particulier
  "ALTER TABLE users ADD COLUMN docSelfieUrl TEXT",
  "ALTER TABLE users ADD COLUMN docCinRectoUrl TEXT",
  "ALTER TABLE users ADD COLUMN docCinVersoUrl TEXT",
  "ALTER TABLE users ADD COLUMN docWorkshopUrl TEXT",

  // Documents Société
  "ALTER TABLE users ADD COLUMN docModel7Url TEXT",
  "ALTER TABLE users ADD COLUMN docStatutesUrl TEXT",
  "ALTER TABLE users ADD COLUMN docTaxUrl TEXT",
  "ALTER TABLE users ADD COLUMN docHqUrl TEXT",
  
  // Adresse atelier/siège
  "ALTER TABLE users ADD COLUMN workshopAddress TEXT"
];

db.serialize(() => {
  columnsToAdd.forEach((query) => {
    db.run(query, (err) => {
      if (err) {
        // On ignore l'erreur si la colonne existe déjà
        if (err.message.includes('duplicate column name')) {
          console.log(`ℹ️  Colonne déjà existante (Ignoré)`);
        } else {
          console.error(`❌ Erreur SQL: ${err.message}`);
        }
      } else {
        console.log(`✅ Colonne ajoutée avec succès.`);
      }
    });
  });
});

db.close(() => {
  console.log('--- Mise à jour terminée ---');
});