import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
// Optionnel pour prévisualiser, sinon icône suffit

class EditJobScreen extends StatefulWidget {
  final dynamic job;
  const EditJobScreen({super.key, required this.job});

  @override
  State<EditJobScreen> createState() => _EditJobScreenState();
}

class _EditJobScreenState extends State<EditJobScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _descController;

  // ⚠️ UTILISEZ VOTRE IP LOCALE
  final String baseUrl = 'http://192.168.1.125:3000';

  late String _selectedSpecialty;
  late String _selectedCity;
  late bool _isUrgent;
  bool _isLoading = false;

  // Listes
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

  // --- GESTION MÉDIAS ---
  final ImagePicker _picker = ImagePicker();

  // Photos
  List<String> _existingPhotoUrls = []; // URLs existantes (à garder)
  final List<XFile> _newPhotos = []; // Nouvelles photos (à uploader)

  // Vidéo
  String? _existingVideoUrl;
  XFile? _newVideo;

  // Audio
  String? _existingAudioUrl;
  FlutterSoundRecorder? _recorder;
  bool _isRecorderInitialized = false;
  bool _isRecording = false;
  String? _newAudioPath;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.job['title']);
    _descController = TextEditingController(text: widget.job['description']);
    _selectedSpecialty = widget.job['specialty'] ?? 'Plomberie';
    _selectedCity = widget.job['city'] ?? 'Casablanca';
    if (!_moroccanCities.contains(_selectedCity)) {
      _selectedCity = _moroccanCities[0];
    }

    _isUrgent =
        widget.job['jobType'] == 'URGENCE' || (widget.job['isUrgent'] == true);

    // Initialisation Médias Existants
    if (widget.job['photoUrls'] != null) {
      if (widget.job['photoUrls'] is List) {
        _existingPhotoUrls = List<String>.from(widget.job['photoUrls']);
      } else if (widget.job['photoUrls'] is String) {
        _existingPhotoUrls = widget.job['photoUrls'].toString().split(',');
      }
    }

    _existingVideoUrl = widget.job['videoUrl'];
    _existingAudioUrl = widget.job['audioUrl'];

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
    super.dispose();
  }

  String _constructUrl(String path) {
    if (path.startsWith('http')) return path;
    String cleanPath = path.replaceAll(RegExp(r'^/?uploads/'), '');
    cleanPath = cleanPath.startsWith('/') ? cleanPath.substring(1) : cleanPath;
    String url = '$baseUrl/uploads/$cleanPath';
    url = url.replaceFirst('localhost', '10.0.2.2');
    url = url.replaceFirst('127.0.0.1', '10.0.2.2');
    return url;
  }

  // --- ACTIONS MÉDIAS ---

  // 1. Photos
  Future<void> _pickPhotos() async {
    final List<XFile> picked = await _picker.pickMultiImage(imageQuality: 80);
    if (picked.isNotEmpty) setState(() => _newPhotos.addAll(picked));
  }

  void _removeExistingPhoto(int index) =>
      setState(() => _existingPhotoUrls.removeAt(index));
  void _removeNewPhoto(int index) => setState(() => _newPhotos.removeAt(index));

  // 2. Vidéo
  Future<void> _pickVideo() async {
    final XFile? vid = await _picker.pickVideo(source: ImageSource.gallery);
    if (vid != null) setState(() => _newVideo = vid);
  }

  void _removeVideo() => setState(() {
    _newVideo = null;
    _existingVideoUrl = null;
  });

  // 3. Audio
  Future<void> _toggleRecording() async {
    if (!_isRecorderInitialized) return;
    if (_isRecording) {
      await _recorder!.stopRecorder();
      setState(() => _isRecording = false);
    } else {
      Directory tempDir = await getTemporaryDirectory();
      _newAudioPath =
          '${tempDir.path}/update_audio_${DateTime.now().millisecondsSinceEpoch}.aac';
      await _recorder!.startRecorder(toFile: _newAudioPath);
      setState(() => _isRecording = true);
    }
  }

  void _deleteNewAudio() => setState(() => _newAudioPath = null);

  // --- ENREGISTREMENT ---
  Future<void> _updateJob() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      var request = http.MultipartRequest(
        'PATCH',
        Uri.parse('$baseUrl/jobs/${widget.job['id']}'),
      );

      // Champs Texte
      request.fields['title'] = _titleController.text;
      request.fields['description'] = _descController.text;
      request.fields['city'] = _selectedCity;
      request.fields['specialty'] = _selectedSpecialty;
      request.fields['jobType'] = _isUrgent ? 'URGENCE' : 'DEVIS';
      request.fields['isUrgent'] = _isUrgent.toString();

      // Liste des photos existantes à garder (séparées par des virgules)
      request.fields['keepPhotoUrls'] = _existingPhotoUrls.join(',');

      // Nouvelles Photos
      for (var photo in _newPhotos) {
        request.files.add(
          await http.MultipartFile.fromPath('photos', photo.path),
        );
      }

      // Nouvelle Vidéo
      if (_newVideo != null) {
        request.files.add(
          await http.MultipartFile.fromPath('video', _newVideo!.path),
        );
      }

      // Nouvel Audio
      if (_newAudioPath != null && File(_newAudioPath!).existsSync()) {
        request.files.add(
          await http.MultipartFile.fromPath('audio', _newAudioPath!),
        );
      }

      var response = await request.send();

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Annonce mise à jour ! ✅"),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        throw Exception("Erreur ${response.statusCode}");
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
    return Scaffold(
      appBar: AppBar(title: const Text("Modifier l'annonce")),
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
                      isExpanded: true,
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
              const SizedBox(height: 15),
              TextFormField(
                controller: _descController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Description",
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v!.isEmpty ? "Requis" : null,
              ),

              const SizedBox(height: 20),
              const Divider(),
              const Text(
                "Photos :",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),

              // Liste Photos (Mélange Existantes + Nouvelles)
              SizedBox(
                height: 100,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    // Photos Existantes
                    ..._existingPhotoUrls.asMap().entries.map((entry) {
                      return Stack(
                        children: [
                          Container(
                            margin: const EdgeInsets.only(right: 10),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                _constructUrl(entry.value),
                                width: 100,
                                height: 100,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            child: InkWell(
                              onTap: () => _removeExistingPhoto(entry.key),
                              child: const Icon(
                                Icons.cancel,
                                color: Colors.red,
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                    // Nouvelles Photos
                    ..._newPhotos.asMap().entries.map((entry) {
                      return Stack(
                        children: [
                          Container(
                            margin: const EdgeInsets.only(right: 10),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(entry.value.path),
                                width: 100,
                                height: 100,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            child: InkWell(
                              onTap: () => _removeNewPhoto(entry.key),
                              child: const Icon(
                                Icons.cancel,
                                color: Colors.red,
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                    // Bouton Ajouter
                    Container(
                      width: 100,
                      height: 100,
                      color: Colors.grey[200],
                      child: IconButton(
                        icon: const Icon(Icons.add_a_photo),
                        onPressed: _pickPhotos,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              const Divider(),
              const Text(
                "Vidéo :",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),

              if (_newVideo != null)
                ListTile(
                  leading: const Icon(Icons.videocam, color: Colors.green),
                  title: const Text("Nouvelle vidéo sélectionnée"),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: _removeVideo,
                  ),
                )
              else if (_existingVideoUrl != null)
                ListTile(
                  leading: const Icon(Icons.videocam, color: Colors.blue),
                  title: const Text("Vidéo existante conservée"),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: _removeVideo,
                  ), // Supprime pour remplacer par rien
                )
              else
                ElevatedButton.icon(
                  onPressed: _pickVideo,
                  icon: const Icon(Icons.video_library),
                  label: const Text("Ajouter/Remplacer Vidéo"),
                ),

              const SizedBox(height: 20),
              const Divider(),
              const Text(
                "Audio :",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),

              if (_isRecording)
                ElevatedButton.icon(
                  onPressed: _toggleRecording,
                  icon: const Icon(Icons.stop),
                  label: const Text("Arrêter l'enregistrement"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                )
              else if (_newAudioPath != null)
                ListTile(
                  title: const Text("Nouvel audio enregistré ✅"),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: _deleteNewAudio,
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: _toggleRecording,
                  icon: const Icon(Icons.mic),
                  label: Text(
                    _existingAudioUrl != null
                        ? "Remplacer l'audio existant"
                        : "Ajouter un audio",
                  ),
                ),

              const SizedBox(height: 20),
              SwitchListTile(
                title: const Text(
                  "URGENCE ?",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                value: _isUrgent,
                activeThumbColor: Colors.red,
                onChanged: (v) => setState(() => _isUrgent = v),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _updateJob,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("ENREGISTRER LES MODIFICATIONS"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
