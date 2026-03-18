import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:multi_video_picker/multi_video_picker.dart';
import 'config.dart';

class QuoteFormScreen extends StatefulWidget {
  final int jobId;
  final int artisanId;

  const QuoteFormScreen({
    super.key,
    required this.jobId,
    required this.artisanId,
  });

  @override
  State<QuoteFormScreen> createState() => _QuoteFormScreenState();
}

class _QuoteFormScreenState extends State<QuoteFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _delayController = TextEditingController();
  final TextEditingController _conditionsController = TextEditingController();
  final TextEditingController _validityController = TextEditingController();
  final TextEditingController _commentController = TextEditingController();

  final String baseUrl = Config.baseUrl;

  bool _isLoading = false;

  // Médias
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _photos = [];
  final List<XFile> _videos = [];
  final List<Uint8List?> _videoThumbnails = [];
  String? _audioPath;
  String? _pdfPath;

  FlutterSoundRecorder? _recorder;
  bool _isRecorderInitialized = false;
  bool _isRecording = false;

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
    _amountController.dispose();
    _delayController.dispose();
    _conditionsController.dispose();
    _validityController.dispose();
    _commentController.dispose();
    _recorder?.closeRecorder();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final List<XFile> picked = await _picker.pickMultiImage(imageQuality: 80);
    if (picked.isNotEmpty) setState(() => _photos.addAll(picked));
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
            thumb = null;
          } catch (_) {
            thumb = null;
          }

          setState(() {
            _videos.add(XFile(uri));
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
        _videos.add(vid);
        _videoThumbnails.add(thumb);
      });
    } catch (e) {
      if (!mounted) return;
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
          '${tempDir.path}/quote_audio_${DateTime.now().millisecondsSinceEpoch}.aac';
      await _recorder!.startRecorder(toFile: _audioPath);
      setState(() => _isRecording = true);
    }
  }

  void _deleteAudio() => setState(() => _audioPath = null);

  Future<void> _pickPdf() async {
    // Pour l'instant, on reste simple : on réutilise le sélecteur de fichiers vidéo / images
    // Sur mobile, un vrai file picker pourrait être branché plus tard.
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
    ); // placeholder
    if (file != null) {
      setState(() => _pdfPath = file.path);
    }
  }

  Future<void> _submitQuote(String status) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final uri = Uri.parse('$baseUrl/quotes');
      final request = http.MultipartRequest('POST', uri);

      // Champs simples
      request.fields['jobId'] = widget.jobId.toString();
      request.fields['artisanId'] = widget.artisanId.toString();
      request.fields['amount'] = _amountController.text;
      request.fields['delay'] = _delayController.text;
      request.fields['conditions'] = _conditionsController.text;
      request.fields['validity'] = _validityController.text;
      request.fields['clientComment'] = _commentController.text;
      request.fields['status'] = status;

      // Photos
      for (final p in _photos) {
        final file = File(p.path);
        if (await file.exists()) {
          request.files.add(
            await http.MultipartFile.fromPath('photos', p.path),
          );
        }
      }

      // Vidéos (plusieurs)
      for (final v in _videos) {
        final file = File(v.path);
        if (await file.exists()) {
          request.files.add(await http.MultipartFile.fromPath('video', v.path));
        }
      }

      // Audio
      if (_audioPath != null) {
        final file = File(_audioPath!);
        if (await file.exists()) {
          request.files.add(
            await http.MultipartFile.fromPath('audio', _audioPath!),
          );
        }
      }

      // PDF
      if (_pdfPath != null) {
        final file = File(_pdfPath!);
        if (await file.exists()) {
          request.files.add(
            await http.MultipartFile.fromPath('pdf', _pdfPath!),
          );
        }
      }

      final streamed = await request.send();
      final statusCode = streamed.statusCode;

      if (statusCode == 201 || statusCode == 200) {
        if (mounted) {
          final msg = status == 'BROUILLON'
              ? 'Brouillon enregistré ✅'
              : 'Devis envoyé au client ✅';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: Colors.green),
          );
          Navigator.pop(context, true);
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Erreur serveur: $statusCode")),
          );
        }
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
      appBar: AppBar(title: const Text("Proposer un devis")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "Montant proposé (DH)",
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v == null || v.isEmpty ? "Montant requis" : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _delayController,
                decoration: const InputDecoration(
                  labelText: "Délai estimé (ex: 3 jours)",
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v == null || v.isEmpty ? "Délai requis" : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _conditionsController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Conditions (inclus, exclusions, paiement...)",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _validityController,
                decoration: const InputDecoration(
                  labelText: "Validité de l'offre (ex: 15 jours)",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _commentController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Message pour le client (optionnel)",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              const Text(
                "Médias du devis (optionnels)",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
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
                            : (_isRecording ? "Enreg..." : "Audio"),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  // PDF
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: _pickPdf,
                        borderRadius: BorderRadius.circular(40),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor:
                              Colors.red.withValues(alpha: 0.08),
                          child: const Icon(
                            Icons.picture_as_pdf,
                            color: Colors.red,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text("PDF", style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Aperçus rapides
              if (_photos.isNotEmpty) ...[
                const SizedBox(height: 4),
                SizedBox(
                  height: 90,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _photos.length,
                    itemBuilder: (context, index) {
                      final p = _photos[index];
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
                                onTap: () => setState(() => _photos.remove(p)),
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

              if (_videos.isNotEmpty && _videoThumbnails.isNotEmpty) ...[
                const SizedBox(height: 4),
                SizedBox(
                  height: 90,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _videos.length,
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
                                  _videos.removeAt(index);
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

              if (_pdfPath != null) ...[
                const SizedBox(height: 4),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.picture_as_pdf, color: Colors.red),
                  title: const Text("PDF de devis ajouté"),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => setState(() => _pdfPath = null),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _isLoading ? null : () => _submitQuote('BROUILLON'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(14),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        "ENREGISTRER LE BROUILLON",
                        style: TextStyle(fontSize: 16),
                      ),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _isLoading ? null : () => _submitQuote('EN_ATTENTE'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(14),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        "ENVOYER AU CLIENT",
                        style: TextStyle(fontSize: 16),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
