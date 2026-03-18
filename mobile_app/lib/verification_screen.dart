import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'config.dart'; // Assurez-vous que ce fichier contient Config.baseUrl

class VerificationScreen extends StatefulWidget {
  // ✅ Ce constructeur correspond maintenant à l'appel venant de ProfileScreen
  final int userId;
  const VerificationScreen({super.key, required this.userId});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;
  String _message = "";

  // Stockage des fichiers
  File? _cinRecto;
  File? _cinVerso;
  File? _photoAtelier;

  // --- SÉLECTION D'IMAGE ---
  Future<void> _pickImage(String type) async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (image != null) {
      setState(() {
        if (type == 'recto') {
          _cinRecto = File(image.path);
        } else if (type == 'verso') {
          _cinVerso = File(image.path);
        } else if (type == 'atelier') {
          _photoAtelier = File(image.path);
        }
      });
    }
  }

  // --- ENVOI AU BACKEND ---
  Future<void> _submitDocuments() async {
    // Validation minimale
    if (_cinRecto == null || _cinVerso == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Veuillez fournir au moins la CIN (Recto et Verso)."),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _message = "";
    });

    try {
      // Création de la requête Multipart
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${Config.baseUrl}/users/verify-request'),
      );

      // Champs texte
      request.fields['userId'] = widget.userId.toString();
      request.fields['workshopAddress'] =
          "Adresse non spécifiée"; // Vous pourrez ajouter un champ texte plus tard

      // Ajout des fichiers
      if (_cinRecto != null) {
        request.files.add(
          await http.MultipartFile.fromPath('docCinRecto', _cinRecto!.path),
        );
      }
      if (_cinVerso != null) {
        request.files.add(
          await http.MultipartFile.fromPath('docCinVerso', _cinVerso!.path),
        );
      }
      if (_photoAtelier != null) {
        request.files.add(
          await http.MultipartFile.fromPath('docWorkshop', _photoAtelier!.path),
        );
      }

      // Envoi de la requête
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() => _message = "Documents envoyés avec succès !");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: Colors.green,
              content: Text("Dossier reçu ! En attente de validation."),
            ),
          );
          // Retour au profil après 2 secondes
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) Navigator.pop(context);
          });
        }
      } else {
        setState(
          () => _message =
              "Erreur serveur : ${response.statusCode} - ${response.body}",
        );
      }
    } catch (e) {
      setState(() => _message = "Erreur connexion : $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- WIDGET D'UPLOAD (Carte visuelle) ---
  Widget _buildUploadCard(String label, File? file, VoidCallback onTap) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 10),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        // InkWell pour l'effet de clic
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              // Aperçu de l'image
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                  image: file != null
                      ? DecorationImage(
                          image: FileImage(file),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: file == null
                    ? const Icon(Icons.camera_alt, color: Colors.grey, size: 30)
                    : null,
              ),
              const SizedBox(width: 20),
              // Texte
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      file != null
                          ? "Image sélectionnée"
                          : "Appuyez pour ajouter",
                      style: TextStyle(
                        color: file != null ? Colors.green : Colors.grey,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Vérification Professionnel"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // En-tête
            Center(
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  size: 60,
                  color: Colors.deepOrange,
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              "Obtenez votre badge VÉRIFIÉ",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text(
              "Pour rassurer vos clients et débloquer toutes les fonctionnalités, veuillez nous envoyer vos justificatifs.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 15),
            ),
            const SizedBox(height: 30),

            // Cartes d'upload
            _buildUploadCard(
              "CIN (Recto) *",
              _cinRecto,
              () => _pickImage('recto'),
            ),
            _buildUploadCard(
              "CIN (Verso) *",
              _cinVerso,
              () => _pickImage('verso'),
            ),
            _buildUploadCard(
              "Photo de l'atelier",
              _photoAtelier,
              () => _pickImage('atelier'),
            ),

            const SizedBox(height: 20),

            // Message d'erreur ou succès
            if (_message.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _message.contains("succès")
                      ? Colors.green.withValues(alpha: 0.1)
                      : Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _message.contains("succès")
                        ? Colors.green
                        : Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

            const SizedBox(height: 20),

            // Bouton d'envoi
            SizedBox(
              height: 55,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submitDocuments,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  elevation: 5,
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.send, color: Colors.white),
                          SizedBox(width: 10),
                          Text(
                            "Envoyer le dossier",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
