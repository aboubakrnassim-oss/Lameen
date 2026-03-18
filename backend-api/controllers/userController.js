// controllers/userController.js
// (Assurez-vous d'importer votre modèle de base de données, ex: User)

exports.verifyRequest = async (req, res) => {
  try {
    const { userId, accountType, address } = req.body;
    const files = req.files;

    console.log(`Reçu demande vérification pour User ${userId} (${accountType})`);

    // 1. Vérification basique des fichiers reçus
    if (!files || Object.keys(files).length === 0) {
      return res.status(400).json({ message: "Aucun fichier reçu." });
    }

    // 2. Préparer les chemins des fichiers pour la BDD
    // On crée un objet dynamique selon ce qu'on a reçu
    let docData = {
      verificationStatus: 'PENDING', // Statut "En Attente"
      workshopAddress: address,      // L'adresse saisie
      submittedAt: new Date()
    };

    // Mapping des fichiers (Backend path)
    if (accountType === 'INDIVIDUAL') {
      if (files.doc_selfie) docData.docSelfieUrl = files.doc_selfie[0].path;
      if (files.doc_cin_recto) docData.docCinRectoUrl = files.doc_cin_recto[0].path;
      if (files.doc_cin_verso) docData.docCinVersoUrl = files.doc_cin_verso[0].path;
      if (files.doc_workshop) docData.docWorkshopUrl = files.doc_workshop[0].path;
    } else {
      // COMPANY
      if (files.doc_model7) docData.docModel7Url = files.doc_model7[0].path;
      if (files.doc_statutes) docData.docStatutesUrl = files.doc_statutes[0].path;
      if (files.doc_tax) docData.docTaxUrl = files.doc_tax[0].path;
      if (files.doc_hq) docData.docHqUrl = files.doc_hq[0].path;
    }

    // 3. Mise à jour en Base de Données
    // (Adaptez cette ligne à votre ORM : Sequelize, Prisma, Mongoose, ou SQL direct)
    // Exemple SQL : UPDATE users SET ? WHERE id = ?
    
    // await User.update(docData, { where: { id: userId } });
    
    // Simulation réponse succès
    console.log("Données à sauvegarder :", docData);

    return res.status(200).json({ 
      message: "Dossier reçu avec succès. En attente de validation.",
      status: "PENDING"
    });

  } catch (error) {
    console.error("Erreur upload verification:", error);
    return res.status(500).json({ message: "Erreur lors du traitement du dossier." });
  }
};