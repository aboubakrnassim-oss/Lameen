import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config.dart';

class AdminAdsScreen extends StatefulWidget {
  const AdminAdsScreen({super.key});

  @override
  State<AdminAdsScreen> createState() => _AdminAdsScreenState();
}

class _AdminAdsScreenState extends State<AdminAdsScreen> {
  List<dynamic> _ads = [];
  bool _isLoading = true;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _fetchAds();
  }

  // --- RÉCUPÉRATION DES CAMPAGNES ---
  Future<void> _fetchAds() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final response = await http.get(Uri.parse('${Config.baseUrl}/ads'));
      if (response.statusCode == 200) {
        if (mounted) {
          setState(() {
            _ads = jsonDecode(response.body);
            _isLoading = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Erreur récupération ads: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- SUPPRESSION SÉCURISÉE ---
  Future<void> _deleteAd(int id) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Supprimer la campagne ?"),
        content: const Text(
          "Cette action retirera la bannière de l'application immédiatement.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Annuler"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Supprimer", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      final response = await http.delete(
        Uri.parse('${Config.baseUrl}/ads/$id'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );
      if (response.statusCode == 200) {
        _fetchAds();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Campagne supprimée avec succès ✅")),
          );
        }
      }
    } catch (e) {
      debugPrint("Erreur suppression: $e");
    }
  }

  // --- DIALOGUE D'AJOUT AVEC CIBLAGE ---
  void _showAddAdDialog() {
    TextEditingController titleController = TextEditingController();
    TextEditingController linkController = TextEditingController();
    String selectedType = 'GENERAL';
    String selectedRole = 'ALL';
    String? selectedSpecialty;
    File? selectedImage;

    final List<String> specialties = [
      'Plomberie',
      'Électricité',
      'Menuiserie',
      'Peinture',
      'Maçonnerie',
      'Étanchéité',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "Lancer une Campagne Pub",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 15),
                GestureDetector(
                  onTap: () async {
                    final XFile? image = await _picker.pickImage(
                      source: ImageSource.gallery,
                    );
                    if (image != null) {
                      setModalState(() => selectedImage = File(image.path));
                    }
                  },
                  child: Container(
                    height: 140,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: selectedImage == null
                        ? const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_a_photo,
                                size: 40,
                                color: Colors.blueAccent,
                              ),
                              Text("Choisir une bannière (Format Paysage)"),
                            ],
                          )
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              selectedImage!,
                              fit: BoxFit.cover,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: "Titre du partenaire",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: linkController,
                  decoration: const InputDecoration(
                    labelText: "Lien WhatsApp ou Web (Optionnel)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 15),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(
                    labelText: "Zone d'affichage",
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'GENERAL',
                      child: Text("Accueil Principal"),
                    ),
                    DropdownMenuItem(
                      value: 'CONTEXTUAL',
                      child: Text("Fiches Chantiers"),
                    ),
                  ],
                  onChanged: (val) => setModalState(() => selectedType = val!),
                ),
                const SizedBox(height: 15),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  decoration: const InputDecoration(
                    labelText: "Cible (Rôle)",
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'ALL',
                      child: Text("Tous les utilisateurs"),
                    ),
                    DropdownMenuItem(
                      value: 'ARTISAN',
                      child: Text("Professionnels uniquement"),
                    ),
                    DropdownMenuItem(
                      value: 'CLIENT',
                      child: Text("Clients uniquement"),
                    ),
                  ],
                  onChanged: (val) => setModalState(() => selectedRole = val!),
                ),
                const SizedBox(height: 15),
                DropdownButtonFormField<String>(
                  initialValue: selectedSpecialty,
                  decoration: const InputDecoration(
                    labelText: "Filtrer par spécialité",
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text("Toutes les spécialités"),
                    ),
                    ...specialties.map(
                      (s) => DropdownMenuItem(value: s, child: Text(s)),
                    ),
                  ],
                  onChanged: (val) =>
                      setModalState(() => selectedSpecialty = val),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (selectedImage != null &&
                          titleController.text.isNotEmpty) {
                        await _uploadAd(
                          selectedImage!,
                          titleController.text,
                          linkController.text,
                          selectedType,
                          selectedRole,
                          selectedSpecialty,
                        );
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueAccent,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text(
                      "ACTIVER LA CAMPAGNE",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _uploadAd(
    File image,
    String title,
    String link,
    String type,
    String role,
    String? specialty,
  ) async {
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${Config.baseUrl}/ads'),
      );
      if (token != null) request.headers['Authorization'] = 'Bearer $token';

      request.fields['title'] = title;
      request.fields['link'] = link;
      request.fields['adType'] = type;
      request.fields['targetRole'] = role;
      if (specialty != null) request.fields['targetSpecialty'] = specialty;

      request.files.add(await http.MultipartFile.fromPath('file', image.path));

      var response = await request.send();
      if (response.statusCode == 201 || response.statusCode == 200) {
        _fetchAds();
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Régie Publicitaire")),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddAdDialog,
        backgroundColor: Colors.blueAccent,
        child: const Icon(Icons.add_photo_alternate, color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _ads.isEmpty
          ? const Center(child: Text("Aucune publicité active"))
          : RefreshIndicator(
              onRefresh: _fetchAds,
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _ads.length,
                itemBuilder: (context, index) {
                  final ad = _ads[index];
                  // Nettoyage de l'URL pour les médias
                  String cleanBaseUrl = Config.baseUrl.split('/api')[0];
                  String imageUrl =
                      '$cleanBaseUrl/uploads/ads/${ad['imageUrl']}';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    elevation: 3,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(12),
                          ),
                          child: Image.network(
                            imageUrl,
                            height: 180,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                height: 180,
                                color: Colors.grey[200],
                                child: const Center(
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            },
                            errorBuilder: (c, e, s) => Container(
                              height: 180,
                              color: Colors.grey[100],
                              child: const Icon(
                                Icons.broken_image,
                                size: 50,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ),
                        ListTile(
                          title: Text(
                            ad['title'] ?? "Sans titre",
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            "Cible: ${ad['targetRole']} | Spécialité: ${ad['targetSpecialty'] ?? 'Toutes'}",
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            onPressed: () => _deleteAd(ad['id']),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }
}
