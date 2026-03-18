import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:multi_video_picker/multi_video_picker.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'config.dart';
import 'location_picker_screen.dart';

class AddJobScreen extends StatefulWidget {
  final int clientId;
  const AddJobScreen({super.key, required this.clientId});

  @override
  State<AddJobScreen> createState() => _AddJobScreenState();
}

class _AddJobScreenState extends State<AddJobScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final String baseUrl = Config.baseUrl;

  String _selectedSpecialty = 'Plomberie';
  String _selectedCity = 'Casablanca';
  // ✅ NOUVEL ÉTAT POUR LA RÉGIE PUB CIBLÉE
  String _materialsProvidedBy = 'ARTISAN';
  // Type d'annonce : DEVIS, APPEL_OFFRE, URGENCE (null = pas encore choisi)
  String? _jobType;
  bool _isLoading = false;

  // Emplacement (Google Maps)
  double? _latitude;
  double? _longitude;
  String? _locationLabel;

  // Champs structurés pour DEMANDE DE DEVIS
  String _typeLieu = 'Appartement'; // Appartement, Maison, Local, Bureau, Autre
  String _occupation = 'Occupé'; // Occupé, Inoccupé, En chantier
  String _etatActuel = 'À rénover'; // À rénover, Neuf, Réparation ponctuelle
  int? _etage;
  bool _hasElevator = false;
  final Set<String> _selectedRooms = {}; // Salle de bain, Cuisine, etc.

  final TextEditingController _objetPrincipalController =
      TextEditingController();
  final TextEditingController _surfaceController = TextEditingController();
  final TextEditingController _contraintesController = TextEditingController();
  final TextEditingController _desiredDateController = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  String _devisUrgence = 'Normal'; // Normal, Urgent, Très urgent
  String _modeFacturation = 'Forfait'; // Forfait, À l'heure, À discuter

  final List<String> _moroccanCities = [
    "Casablanca",
    "Rabat",
    "Fès",
    "Tanger",
    "Marrakech",
    "Agadir",
    "Meknès",
    "Oujda",
    "Kenitra",
    "Tétouan",
    "Safi",
    "Mohammedia",
    "Khouribga",
    "El Jadida",
    "Béni Mellal",
    "Nador",
    "Témara",
    "Salé",
    "Errachidia",
    "Laayoune",
    "Dakhla",
  ];

  // Médias
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _selectedPhotos = [];
  final List<XFile> _selectedVideos = [];
  final List<Uint8List?> _videoThumbnails = [];

  // Audio
  FlutterSoundRecorder? _recorder;
  bool _isRecorderInitialized = false;
  bool _isRecording = false;
  String? _audioPath;

  @override
  void initState() {
    super.initState();
    _initRecorder();
  }

  Future<void> _initRecorder() async {
    _recorder = FlutterSoundRecorder();
    await _recorder!.openRecorder();
    await Permission.microphone.request();
    setState(() => _isRecorderInitialized = true);
  }

  @override
  void dispose() {
    _recorder!.closeRecorder();
    _titleController.dispose();
    _descController.dispose();
    _objetPrincipalController.dispose();
    _surfaceController.dispose();
    _contraintesController.dispose();
    _desiredDateController.dispose();
    _budgetController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  // --- Sélecteurs ---
  Future<void> _pickPhotos() async {
    final List<XFile> picked = await _picker.pickMultiImage(imageQuality: 80);
    if (picked.isNotEmpty) setState(() => _selectedPhotos.addAll(picked));
  }

  Future<void> _pickVideo() async {
    try {
      // 1) Tentative via le plugin multi-sélection (galerie)
      final res = await MultiVideoPicker.pickVideos();
      if (res != null) {
        for (final uri in res.uris) {
          Uint8List? thumb;
          try {
            thumb = await VideoThumbnail.thumbnailData(
              video: uri,
              imageFormat: ImageFormat.PNG,
              maxWidth: 200,
              quality: 75,
            );
          } on MissingPluginException {
            // Plugin de thumbnail non dispo : on garde la vidéo sans vignette
            thumb = null;
          } catch (_) {
            thumb = null;
          }

          setState(() {
            _selectedVideos.add(XFile(uri));
            _videoThumbnails.add(thumb);
          });
        }
        return;
      }

      // 2) Fallback : sélection simple via image_picker
      final XFile? vid = await _picker.pickVideo(source: ImageSource.gallery);
      if (vid == null) return;

      Uint8List? thumb;
      try {
        thumb = await VideoThumbnail.thumbnailData(
          video: vid.path,
          imageFormat: ImageFormat.PNG,
          maxWidth: 200,
          quality: 75,
        );
      } on MissingPluginException {
        thumb = null;
      } catch (_) {
        thumb = null;
      }

      setState(() {
        _selectedVideos.add(vid);
        _videoThumbnails.add(thumb);
      });
    } catch (e) {
      if (!mounted) return;
      // Erreurs globales seulement (ex: MultiVideoPicker lui‑même)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Erreur lors de la sélection des vidéos."),
        ),
      );
    }
  }

  Future<void> _toggleRecording() async {
    if (!_isRecorderInitialized) return;
    if (_isRecording) {
      await _recorder!.stopRecorder();
      setState(() => _isRecording = false);
    } else {
      Directory tempDir = await getTemporaryDirectory();
      _audioPath =
          '${tempDir.path}/audio_${DateTime.now().millisecondsSinceEpoch}.aac';
      await _recorder!.startRecorder(toFile: _audioPath);
      setState(() => _isRecording = true);
    }
  }

  void _deleteAudio() => setState(() => _audioPath = null);

  Future<void> _pickLocation({required bool locateOnStart}) async {
    final initial =
        (_latitude != null && _longitude != null) ? LatLng(_latitude!, _longitude!) : null;

    final res = await Navigator.push<LocationPickerResult>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialLocation: initial,
          locateOnStart: locateOnStart,
        ),
      ),
    );

    if (res == null || !mounted) return;
    setState(() {
      _latitude = res.latitude;
      _longitude = res.longitude;
      _locationLabel = res.addressLabel;
    });
  }

  // --- Widget Sélecteur de Matériaux ---
  Widget _buildMaterialsPicker() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Qui fournit les matériaux ?",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text("Artisan"),
                  selected: _materialsProvidedBy == 'ARTISAN',
                  selectedColor: Colors.blue.withValues(alpha: 0.2),
                  onSelected: (val) {
                    if (val) setState(() => _materialsProvidedBy = 'ARTISAN');
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceChip(
                  label: const Text("Client"),
                  selected: _materialsProvidedBy == 'CLIENT',
                  selectedColor: Colors.blue.withValues(alpha: 0.2),
                  onSelected: (val) {
                    if (val) setState(() => _materialsProvidedBy = 'CLIENT');
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // --- Envoi ---
  Future<void> _submitJob() async {
    if (_jobType == null) return; // Sécurité : devrait déjà être choisi
    if (!_formKey.currentState!.validate()) return;
    if (_latitude == null || _longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Veuillez choisir l’emplacement sur la carte.")),
      );
      return;
    }
    setState(() => _isLoading = true);

    try {
      var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/jobs'));

      request.fields['title'] = _titleController.text;

      // Description : si DEMANDE DE DEVIS, on génère un bloc structuré
      if (_jobType == 'DEVIS') {
        final String structuredDescription =
            '''
[DEMANDE DE DEVIS STRUCTURÉE]
Type de lieu: $_typeLieu
Occupation: $_occupation
Étage: ${_etage?.toString() ?? '-'}
Ascenseur: ${_hasElevator ? 'Oui' : 'Non'}
Pièces concernées: ${_selectedRooms.isEmpty ? '-' : _selectedRooms.join(', ')}
Surface approximative: ${_surfaceController.text.isEmpty ? '-' : '${_surfaceController.text} m²'}
État actuel: $_etatActuel
Date souhaitée de début: ${_desiredDateController.text.isEmpty ? '-' : _desiredDateController.text}
Urgence: $_devisUrgence
Budget approximatif: ${_budgetController.text.isEmpty ? '-' : _budgetController.text}
Type de facturation: $_modeFacturation
Contraintes particulières: ${_contraintesController.text.isEmpty ? '-' : _contraintesController.text}

[Description libre]
${_descController.text}

[Notes supplémentaires]
${_notesController.text}
''';
        request.fields['description'] = structuredDescription;
      } else {
        // Autres types d'annonces : on garde la description libre seulement
        request.fields['description'] = _descController.text;
      }
      request.fields['city'] = _selectedCity;
      request.fields['specialty'] = _selectedSpecialty;
      // URGENCE uniquement si type = URGENCE
      final bool isUrgent = _jobType == 'URGENCE';
      request.fields['isUrgent'] = isUrgent.toString();
      request.fields['jobType'] = _jobType!;
      request.fields['clientId'] = widget.clientId.toString();
      // ✅ ENVOI DU CHAMP POUR LE CIBLAGE PUB
      request.fields['materialsProvidedBy'] = _materialsProvidedBy;
      request.fields['latitude'] = _latitude.toString();
      request.fields['longitude'] = _longitude.toString();

      // 1. PHOTOS
      for (var photo in _selectedPhotos) {
        File file = File(photo.path);
        if (await file.exists()) {
          request.files.add(
            await http.MultipartFile.fromPath('photos', photo.path),
          );
        }
      }

      // 2. VIDEOS
      for (var v in _selectedVideos) {
        final file = File(v.path);
        if (await file.exists()) {
          request.files.add(await http.MultipartFile.fromPath('video', v.path));
        }
      }

      // 3. AUDIO
      if (_audioPath != null) {
        File aud = File(_audioPath!);
        if (await aud.exists()) {
          request.files.add(
            await http.MultipartFile.fromPath('audio', _audioPath!),
          );
        }
      }

      var response = await request.send();

      if (response.statusCode == 201) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Annonce publiée ! ✅"),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        throw Exception("Erreur serveur ${response.statusCode}");
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Erreur: $e")));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // ÉTAPE 1 : écran de choix du type d'annonce uniquement
    if (_jobType == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Nouvelle Annonce")),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              const Text(
                "Quel type d'annonce voulez-vous publier ?",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: () => setState(() => _jobType = 'DEVIS'),
                child: const Text(
                  "Demande de devis",
                  style: TextStyle(fontSize: 16),
                ),
              ),
              const SizedBox(height: 15),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: () => setState(() => _jobType = 'APPEL_OFFRE'),
                child: const Text(
                  "Appel d'offre",
                  style: TextStyle(fontSize: 16),
                ),
              ),
              const SizedBox(height: 15),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => setState(() => _jobType = 'URGENCE'),
                child: const Text("Urgence", style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      );
    }

    // ÉTAPE 2 : formulaire complet une fois le type choisi
    return Scaffold(
      appBar: AppBar(title: const Text("Nouvelle Annonce")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: "Titre",
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v!.isEmpty ? "Requis" : null,
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField(
                      initialValue: _selectedSpecialty,
                      items:
                          [
                                "Plomberie",
                                "Electricité",
                                "Menuiserie",
                                "Peinture",
                                "Maçonnerie",
                              ]
                              .map(
                                (e) =>
                                    DropdownMenuItem(value: e, child: Text(e)),
                              )
                              .toList(),
                      onChanged: (v) =>
                          setState(() => _selectedSpecialty = v.toString()),
                      decoration: const InputDecoration(
                        labelText: "Spécialité",
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField(
                      initialValue: _selectedCity,
                      items: _moroccanCities
                          .map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: Text(e, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _selectedCity = v.toString()),
                      decoration: const InputDecoration(
                        labelText: "Ville",
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Emplacement
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.withValues(alpha: 0.12)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Emplacement",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _locationLabel ??
                          ((_latitude != null && _longitude != null)
                              ? "${_latitude!.toStringAsFixed(5)}, ${_longitude!.toStringAsFixed(5)}"
                              : "Aucun emplacement sélectionné"),
                      style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickLocation(locateOnStart: false),
                            icon: const Icon(Icons.map_outlined),
                            label: const Text("Choisir sur la carte"),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _pickLocation(locateOnStart: true),
                            icon: const Icon(Icons.my_location),
                            label: const Text("Ma position"),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ✅ INSERTION DU SÉLECTEUR DE MATÉRIAUX
              _buildMaterialsPicker(),

              const SizedBox(height: 20),

              // Si DEMANDE DE DEVIS, on affiche les champs structurés avant la description
              if (_jobType == 'DEVIS') ...[
                const Text(
                  "Votre logement",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _typeLieu,
                        items:
                            const [
                                  "Appartement",
                                  "Maison",
                                  "Local commercial",
                                  "Bureau",
                                  "Autre",
                                ]
                                .map(
                                  (e) => DropdownMenuItem(
                                    value: e,
                                    child: Text(e),
                                  ),
                                )
                                .toList(),
                        onChanged: (v) =>
                            setState(() => _typeLieu = v ?? _typeLieu),
                        decoration: const InputDecoration(
                          labelText: "Type de lieu",
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _occupation,
                        items: const ["Occupé", "Inoccupé", "En chantier"]
                            .map(
                              (e) => DropdownMenuItem(value: e, child: Text(e)),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _occupation = v ?? _occupation),
                        decoration: const InputDecoration(
                          labelText: "Occupation",
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: "Étage (optionnel)",
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) {
                        setState(() {
                          _etage = int.tryParse(v);
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Ascenseur"),
                        Switch(
                          value: _hasElevator,
                          onChanged: (v) => setState(() => _hasElevator = v),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 15),

                const Text(
                  "Détails des travaux",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _objetPrincipalController,
                  decoration: const InputDecoration(
                    labelText: "Objet principal (ex: refaire salle de bain)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _surfaceController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: "Surface approximative (m²)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                const Text("Pièces concernées"),
                Wrap(
                  spacing: 8,
                  children:
                      [
                        "Salle de bain",
                        "Cuisine",
                        "Salon / Séjour",
                        "Chambre",
                        "Extérieur",
                      ].map((room) {
                        final selected = _selectedRooms.contains(room);
                        return FilterChip(
                          label: Text(room),
                          selected: selected,
                          onSelected: (v) {
                            setState(() {
                              if (v) {
                                _selectedRooms.add(room);
                              } else {
                                _selectedRooms.remove(room);
                              }
                            });
                          },
                        );
                      }).toList(),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _etatActuel,
                  items: const ["À rénover", "Neuf", "Réparation ponctuelle"]
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) =>
                      setState(() => _etatActuel = v ?? _etatActuel),
                  decoration: const InputDecoration(
                    labelText: "État actuel",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _contraintesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText:
                        "Contraintes particulières (bruit, accès, horaires...)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 15),

                const Text(
                  "Planning & budget",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _desiredDateController,
                  decoration: const InputDecoration(
                    labelText: "Date souhaitée de début (optionnel)",
                    hintText: "Ex: courant mai, dès que possible...",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _devisUrgence,
                  items: const ["Normal", "Urgent", "Très urgent"]
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) =>
                      setState(() => _devisUrgence = v ?? _devisUrgence),
                  decoration: const InputDecoration(
                    labelText: "Niveau d'urgence",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _budgetController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: "Budget approximatif (DH, optionnel)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _modeFacturation,
                  items: const ["Forfait", "À l'heure", "À discuter"]
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) =>
                      setState(() => _modeFacturation = v ?? _modeFacturation),
                  decoration: const InputDecoration(
                    labelText: "Type de facturation souhaité",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // Description libre (toujours présente)
              TextFormField(
                controller: _descController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Description",
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v!.isEmpty ? "Requis" : null,
              ),
              const SizedBox(height: 10),

              // Notes supplémentaires (utiles surtout pour les devis)
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Notes supplémentaires (optionnel)",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              const Divider(),

              // Médias (Photos, Vidéo, Audio) avec boutons circulaires
              const SizedBox(height: 10),
              Wrap(
                spacing: 24,
                runSpacing: 16,
                alignment: WrapAlignment.center,
                children: [
                  // Photos
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: _pickPhotos,
                        borderRadius: BorderRadius.circular(40),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor: Colors.blue.withValues(alpha: 0.08),
                          child: const Icon(
                            Icons.add_a_photo,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text("Photos", style: TextStyle(fontSize: 12)),
                    ],
                  ),
                  // Vidéo
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: _pickVideo,
                        borderRadius: BorderRadius.circular(40),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor:
                              Colors.deepPurple.withValues(alpha: 0.08),
                          child: const Icon(
                            Icons.videocam,
                            color: Colors.deepPurple,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text("Vidéo", style: TextStyle(fontSize: 12)),
                    ],
                  ),
                  // Audio
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: _toggleRecording,
                        borderRadius: BorderRadius.circular(40),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor:
                              Colors.orange.withValues(alpha: 0.08),
                          child: Icon(
                            _isRecording ? Icons.stop : Icons.mic,
                            color: Colors.orange,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _audioPath != null
                            ? "Audio ajouté"
                            : (_isRecording ? "Enregistrement..." : "Audio"),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Aperçus rapides des médias sélectionnés
              if (_selectedPhotos.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 90,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _selectedPhotos.length,
                    itemBuilder: (context, index) {
                      final p = _selectedPhotos[index];
                      return Container(
                        margin: const EdgeInsets.only(right: 8),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(p.path),
                                width: 90,
                                height: 90,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              right: 0,
                              top: 0,
                              child: InkWell(
                                onTap: () =>
                                    setState(() => _selectedPhotos.remove(p)),
                                child: const CircleAvatar(
                                  radius: 10,
                                  backgroundColor: Colors.black54,
                                  child: Icon(
                                    Icons.close,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],

              if (_selectedVideos.isNotEmpty &&
                  _videoThumbnails.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 90,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _selectedVideos.length,
                    itemBuilder: (context, index) {
                      final thumb = _videoThumbnails[index];
                      return Container(
                        margin: const EdgeInsets.only(right: 8),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: thumb != null
                                  ? Image.memory(
                                      thumb,
                                      width: 140,
                                      height: 80,
                                      fit: BoxFit.cover,
                                    )
                                  : Container(
                                      width: 140,
                                      height: 80,
                                      color: Colors.black12,
                                    ),
                            ),
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Colors.black45,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.play_arrow,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            Positioned(
                              right: 4,
                              top: 4,
                              child: InkWell(
                                onTap: () => setState(() {
                                  _selectedVideos.removeAt(index);
                                  _videoThumbnails.removeAt(index);
                                }),
                                child: const CircleAvatar(
                                  radius: 10,
                                  backgroundColor: Colors.black54,
                                  child: Icon(
                                    Icons.close,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],

              if (_audioPath != null && !_isRecording) ...[
                const SizedBox(height: 4),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.mic, color: Colors.orange),
                  title: const Text("Note vocale enregistrée"),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: _deleteAudio,
                  ),
                ),
              ],

              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _isLoading ? null : _submitJob,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(15),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("PUBLIER L'ANNONCE"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
