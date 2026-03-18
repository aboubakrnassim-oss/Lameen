import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:geolocator/geolocator.dart';
import 'config.dart'; // ✅ Assurez-vous que Config est importé
import 'quote_form_screen.dart';
import 'translations.dart';

class JobDetailScreen extends StatefulWidget {
  final dynamic job;
  final int currentUserId;
  final bool isArtisan;

  const JobDetailScreen({
    super.key,
    required this.job,
    required this.currentUserId,
    required this.isArtisan,
  });

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  bool isLoading = false;
  final String baseUrl = Config.baseUrl; // ✅ Utilisation de Config.baseUrl
  final MapController _mapController = MapController();

  // --- NOUVEAUX ÉTATS POUR LES PUBS ---
  Map<String, dynamic>? _contextualAd;
  bool _isLoadingAd = true;

  // Audio
  final FlutterSoundPlayer _player = FlutterSoundPlayer();
  bool _isPlaying = false;
  bool _isPlayerInitialized = false;
  StreamSubscription? _playerSubscription;
  double _currentPosition = 0;
  double _totalDuration = 0;

  // Vidéos (plusieurs possibles)
  final List<String> _videoUrls = [];
  int? _currentVideoIndex;
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;
  bool _isVideoInitialized = false;

  // Suivi de position en temps réel
  io.Socket? _locationSocket;
  StreamSubscription<Position>? _positionSubscription;
  LatLng? _artisanLiveLocation;
  bool _artisanTrackingStarted = false;
  double? _distanceKm;
  int? _etaMinutes;

  // Devis reçus (côté client)
  final List<dynamic> _quotes = [];
  bool _isLoadingQuotes = false;
  bool _quotesLoaded = false;

  // Job complet chargé depuis l'API (avec médias / GPS complets)
  Map<String, dynamic>? _fullJob;

  late String _currentStatus;
  late int? _currentArtisanId;

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.job['status'] ?? 'OPEN';

    _currentArtisanId = widget.job['artisanId'];
    if (_currentArtisanId == null && widget.job['artisan'] != null) {
      _currentArtisanId = widget.job['artisan']['id'];
    }

    _initPlayer();
    _initVideo();
    _fetchContextualAd(); // ✅ Charger la pub ciblée
    _fetchFullJob(); // Charger la version complète du job (médias, GPS...)
  }

  Map<String, dynamic> get _job =>
      (_fullJob ?? widget.job) as Map<String, dynamic>;

  // --- LOGIQUE RÉCUPÉRATION PUB CIBLÉE ---
  Future<void> _fetchContextualAd() async {
    try {
      final String role = _job['materialsProvidedBy'] ?? 'ARTISAN';
      final String specialty = _job['specialty'] ?? '';

      final response = await http.get(
        Uri.parse(
          '$baseUrl/ads?type=CONTEXTUAL&role=$role&specialty=$specialty',
        ),
      );

      if (response.statusCode == 200) {
        final List<dynamic> ads = jsonDecode(response.body);
        if (ads.isNotEmpty && mounted) {
          setState(() {
            _contextualAd = ads.first;
            _isLoadingAd = false;
          });
        }
      }
    } catch (e) {
      debugPrint("Erreur Ad: $e");
    } finally {
      if (mounted) setState(() => _isLoadingAd = false);
    }
  }

  // Charge la version complète du job (avec médias / GPS complets)
  Future<void> _fetchFullJob() async {
    try {
      final id = _job['id'];
      if (id == null) return;
      final response = await http.get(Uri.parse('$baseUrl/jobs/$id'));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (!mounted) return;
        setState(() {
          _fullJob = data;
        });
        // Ré-initialiser la vidéo si des URLs sont disponibles dans le job complet
        if ((_fullJob?['videoUrls'] != null) ||
            (_fullJob?['videoUrl'] != null) ||
            (_fullJob?['mediaUrl'] != null)) {
          _initVideo(0);
        }
      }
    } catch (e) {
      debugPrint('Erreur chargement job complet: $e');
    }
  }

  String _constructUrl(String path) {
    if (path.startsWith('http')) return path;
    String cleanPath = path.replaceAll(RegExp(r'^/?uploads/'), '');
    cleanPath = cleanPath.startsWith('/') ? cleanPath.substring(1) : cleanPath;
    return '$baseUrl/uploads/$cleanPath';
  }

  // --- LOGIQUE MÉDIA (vidéos multiples) ---
  Future<void> _initVideo([int index = 0]) async {
    // Construire la liste des vidéos à partir du job (nouveau schéma + rétro‑compatibilité)
    final sourceJob = _fullJob ?? widget.job;

    if (_videoUrls.isEmpty) {
      final dynamic rawVideoUrls = sourceJob['videoUrls'];
      if (rawVideoUrls is List) {
        _videoUrls.addAll(
          rawVideoUrls.whereType<String>().where((e) => e.isNotEmpty),
        );
      } else if (rawVideoUrls is String && rawVideoUrls.isNotEmpty) {
        _videoUrls.addAll(
          rawVideoUrls
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty),
        );
      } else {
        // Ancien champ unique `videoUrl` ou `mediaUrl`
        String? single = sourceJob['videoUrl'];
        if (single == null && sourceJob['mediaUrl'] != null) {
          final String m = sourceJob['mediaUrl'];
          if (m.toLowerCase().endsWith('.mp4')) single = m;
        }
        if (single != null && single.isNotEmpty) {
          _videoUrls.add(single);
        }
      }
    }

    if (_videoUrls.isEmpty) return;

    // Protéger l'index
    if (index < 0 || index >= _videoUrls.length) return;
    _currentVideoIndex = index;

    // Nettoyer l’ancien contrôleur (APIs synchrones)
    _videoPlayerController?.dispose();
    _videoPlayerController = null;
    _chewieController?.dispose();
    _chewieController = null;
    _isVideoInitialized = false;

    final String vidPath = _videoUrls[index];
    final String finalUrl = _constructUrl(vidPath);

    _videoPlayerController = VideoPlayerController.networkUrl(
      Uri.parse(finalUrl),
    );
    try {
      await _videoPlayerController!.initialize();
      _chewieController = ChewieController(
        videoPlayerController: _videoPlayerController!,
        autoPlay: false,
        aspectRatio: _videoPlayerController!.value.aspectRatio,
      );
      if (mounted) {
        setState(() => _isVideoInitialized = true);
      }
    } catch (e) {
      debugPrint("Video Error: $e");
    }
  }

  Future<void> _initPlayer() async {
    await _player.openPlayer();
    await _player.setSubscriptionDuration(const Duration(milliseconds: 100));
    setState(() => _isPlayerInitialized = true);
  }

  Future<void> _fetchQuotes() async {
    if (_isLoadingQuotes || _quotesLoaded) return;
    setState(() {
      _isLoadingQuotes = true;
    });
    try {
      final response =
          await http.get(Uri.parse('$baseUrl/quotes/job/${_job['id']}'));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          _quotes
            ..clear()
            ..addAll(data);
          _quotesLoaded = true;
        });
      }
    } catch (e) {
      debugPrint('Erreur chargement devis: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingQuotes = false;
        });
      }
    }
  }

  Future<void> _acceptQuote(int quoteId) async {
    setState(() {
      isLoading = true;
    });
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/quotes/$quoteId/accept'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'clientId': widget.currentUserId}),
      );
      if (response.statusCode == 200) {
        // Mettre à jour les devis en mémoire
        setState(() {
          for (final q in _quotes) {
            if (q['id'] == quoteId) {
              q['status'] = 'ACCEPTE';
              _currentArtisanId = q['artisanId'] ?? q['artisan']?['id'];
            } else {
              q['status'] = 'REFUSE';
            }
          }
          _currentStatus = 'TAKEN';
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Erreur lors de l'acceptation du devis (${response.statusCode})",
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Erreur acceptQuote: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _playerSubscription?.cancel();
    _player.closePlayer();
    _videoPlayerController?.dispose();
    _chewieController?.dispose();
    _positionSubscription?.cancel();
    _locationSocket?.disconnect();
    super.dispose();
  }

  String _formatDuration(double durationInSeconds) {
    Duration duration = Duration(seconds: durationInSeconds.toInt());
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return "${twoDigits(duration.inMinutes.remainder(60))}:${twoDigits(duration.inSeconds.remainder(60))}";
  }

  Future<void> _toggleAudio() async {
    if (!_isPlayerInitialized || _job['audioUrl'] == null) return;
    if (_isPlaying) {
      await _player.stopPlayer();
      _playerSubscription?.cancel();
      setState(() {
        _isPlaying = false;
        _currentPosition = 0;
      });
    } else {
      String audioUrl = _constructUrl(_job['audioUrl']);
      await _player.startPlayer(
        fromURI: audioUrl,
        whenFinished: () {
          setState(() {
            _isPlaying = false;
            _currentPosition = 0;
          });
          _playerSubscription?.cancel();
        },
      );
      _playerSubscription = _player.onProgress!.listen((e) {
        setState(() {
          _currentPosition = e.position.inSeconds.toDouble();
          _totalDuration = e.duration.inSeconds.toDouble();
        });
      });
      setState(() => _isPlaying = true);
    }
  }

  Future<void> _seekTo(double value) async {
    if (!_isPlayerInitialized) return;
    await _player.seekToPlayer(Duration(seconds: value.toInt()));
    setState(() => _currentPosition = value);
  }

  // --- SOCKET POUR SUIVI POSITION ARTISAN ---
  void _connectLocationSocket() {
    if (_locationSocket != null) return;

    final String socketUrl = baseUrl.replaceAll('/api', '');

    _locationSocket = io.io(
      socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setQuery({'userId': widget.currentUserId.toString()})
          .enableAutoConnect()
          .build(),
    );

    _locationSocket!.onConnect(
      (_) => debugPrint('Connecté au serveur Socket pour la localisation'),
    );

    // Réception de la position temps réel côté client
    _locationSocket!.on('locationUpdate', (data) {
      if (!mounted) return;
      try {
        final int jobId = data['jobId'] as int;
        if (jobId != _job['id']) return;

        final double lat = (data['lat'] as num).toDouble();
        final double lng = (data['lng'] as num).toDouble();

        // Calcul distance / ETA si le chantier a un GPS
        double? distanceKm;
        int? etaMinutes;
        final double? jobLat = double.tryParse(
          widget.job['latitude']?.toString() ?? '',
        );
        final double? jobLng = double.tryParse(
          widget.job['longitude']?.toString() ?? '',
        );
        if (jobLat != null && jobLng != null) {
          final start = LatLng(lat, lng);
          final dest = LatLng(jobLat, jobLng);
          final distance = Distance();
          final meters = distance(start, dest);
          distanceKm = meters / 1000.0;
          final estMinutes = (distanceKm / 40.0 * 60.0).round();
          etaMinutes = estMinutes < 1 ? 1 : estMinutes;
        }

        if (!mounted) return;
        setState(() {
          _artisanLiveLocation = LatLng(lat, lng);
          _distanceKm = distanceKm;
          _etaMinutes = etaMinutes;
        });

        // La carte suit automatiquement l'artisan côté client
        if (_artisanLiveLocation != null) {
          _mapController.move(_artisanLiveLocation!, 16.0);
        }
      } catch (_) {}
    });
  }

  Future<void> _startArtisanLocationTracking() async {
    if (_artisanTrackingStarted) return;

    // L'artisan doit être connecté et sur ce chantier
    _connectLocationSocket();

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return;
    }

    _artisanTrackingStarted = true;

    _positionSubscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
          ),
        ).listen((Position pos) {
          final socket = _locationSocket;
          if (socket == null) return;

          socket.emit('updateLocation', {
            'artisanId': widget.currentUserId,
            'jobId': _job['id'],
            'lat': pos.latitude,
            'lng': pos.longitude,
          });
        });
  }

  // --- ACTIONS MÉTIER (PRÉSERVÉES) ---
  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) await launchUrl(launchUri);
  }

  Future<void> _openWhatsApp(String phoneNumber) async {
    String message = Uri.encodeComponent(
      "Bonjour, j'ai accepté votre chantier.",
    );
    Uri whatsappUrl = Uri.parse(
      "https://wa.me/${phoneNumber.replaceAll(RegExp(r'\D'), '')}?text=$message",
    );
    if (await canLaunchUrl(whatsappUrl)) {
      await launchUrl(whatsappUrl, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openMapRoute(double lat, double lng) async {
    // Essaye d'abord l'application de navigation par défaut via le schéma "geo:"
    final Uri geoUri = Uri.parse("geo:$lat,$lng?q=$lat,$lng");

    // Fallback : Google Maps (application)
    final Uri googleMapsAppUri = Uri.parse(
      "google.navigation:q=$lat,$lng&mode=d",
    );

    // Fallback : Google Maps (web) si aucune app n'est dispo
    final Uri googleMapsWebUri = Uri.parse(
      "https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving",
    );

    if (await canLaunchUrl(geoUri)) {
      await launchUrl(geoUri, mode: LaunchMode.externalApplication);
    } else if (await canLaunchUrl(googleMapsAppUri)) {
      await launchUrl(googleMapsAppUri, mode: LaunchMode.externalApplication);
    } else if (await canLaunchUrl(googleMapsWebUri)) {
      await launchUrl(googleMapsWebUri, mode: LaunchMode.externalApplication);
    } else {
      // Aucun moyen d'ouvrir un itinéraire trouvé
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Impossible d'ouvrir l'itinéraire sur ce téléphone."),
          ),
        );
    }
  }

  Future<void> _acceptJob() async {
    setState(() => isLoading = true);
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/jobs/${_job['id']}/accept'),
        body: {'artisanId': widget.currentUserId.toString()},
      );
      if (response.statusCode == 200) {
        setState(() {
          _currentStatus = 'TAKEN';
          _currentArtisanId = widget.currentUserId;
        });
      }
    } catch (e) {
      debugPrint(e.toString());
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _withdrawJob() async {
    setState(() => isLoading = true);
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/jobs/${_job['id']}/withdraw'),
        body: {'artisanId': widget.currentUserId.toString()},
      );
      if (response.statusCode == 200) {
        if (!mounted) return;
        setState(() {
          _currentStatus = 'OPEN';
          _currentArtisanId = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Vous vous êtes désisté de ce chantier."),
          ),
        );
        Navigator.pop(context, true);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Erreur lors du désistement (${response.statusCode})",
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint(e.toString());
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Erreur: $e")));
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteJob() async {
    final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text("Supprimer l'annonce"),
            content: const Text(
              "Voulez-vous vraiment supprimer cette annonce ? Cette action est irréversible.",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Annuler"),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  "Supprimer",
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirm) return;

    setState(() => isLoading = true);
    try {
      final id = _job['id'];
      final response = await http.delete(Uri.parse('$baseUrl/jobs/$id'));
      if (!mounted) return;
      if (response.statusCode == 200 || response.statusCode == 204) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Annonce supprimée avec succès."),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Erreur lors de la suppression (${response.statusCode})",
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      debugPrint('Erreur suppression job: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur: $e")),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }
  void _navigateToEdit() {
    final titleController =
        TextEditingController(text: _job['title']?.toString() ?? '');
    final descController =
        TextEditingController(text: _job['description']?.toString() ?? '');

    // Préremplir ville et spécialité avec les valeurs actuelles
    String currentCity = _job['city']?.toString() ?? '';
    String currentSpecialty = _job['specialty']?.toString() ?? '';

    // Listes de référence
    final List<String> allCities = getCities();
    final List<String> allSpecialties = getSpecialties();

    if (currentCity.isEmpty && allCities.isNotEmpty) {
      currentCity = allCities.first;
    }
    if (currentSpecialty.isEmpty && allSpecialties.isNotEmpty) {
      currentSpecialty = allSpecialties.first;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Modifier l'annonce"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: "Titre",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Description",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: allSpecialties.contains(currentSpecialty)
                    ? currentSpecialty
                    : (allSpecialties.isNotEmpty ? allSpecialties.first : null),
                items: allSpecialties
                    .map(
                      (s) => DropdownMenuItem<String>(
                        value: s,
                        child: Text(s),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    currentSpecialty = val;
                  }
                },
                decoration: const InputDecoration(
                  labelText: "Spécialité",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: allCities.contains(currentCity)
                    ? currentCity
                    : (allCities.isNotEmpty ? allCities.first : null),
                items: allCities
                    .map(
                      (c) => DropdownMenuItem<String>(
                        value: c,
                        child: Text(c, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    currentCity = val;
                  }
                },
                decoration: const InputDecoration(
                  labelText: "Ville",
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Annuler"),
          ),
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              try {
                final id = _job['id'];
                final response = await http.patch(
                  Uri.parse('$baseUrl/jobs/$id'),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode({
                    'title': titleController.text.trim(),
                    'description': descController.text.trim(),
                    'city': currentCity,
                    'specialty': currentSpecialty,
                    // Préserver les médias existants pour éviter qu'ils soient effacés côté backend
                    if (_job.containsKey('photoUrls'))
                      'photoUrls': _job['photoUrls'],
                    if (_job.containsKey('videoUrls'))
                      'videoUrls': _job['videoUrls'],
                    if (_job.containsKey('videoUrl'))
                      'videoUrl': _job['videoUrl'],
                    if (_job.containsKey('mediaUrl'))
                      'mediaUrl': _job['mediaUrl'],
                    if (_job.containsKey('audioUrl'))
                      'audioUrl': _job['audioUrl'],
                  }),
                );
                if (!mounted) return;
                if (response.statusCode == 200) {
                  final updated =
                      jsonDecode(response.body) as Map<String, dynamic>;
                  setState(() {
                    _fullJob = updated;
                  });
                  navigator.pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Annonce mise à jour."),
                      backgroundColor: Colors.green,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        "Erreur lors de la mise à jour (${response.statusCode})",
                      ),
                    ),
                  );
                }
              } catch (e) {
                if (!mounted) return;
                debugPrint('Erreur update job: $e');
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Erreur: $e")),
                );
              }
            },
            child: const Text("Enregistrer"),
          ),
        ],
      ),
    );
  }

  // ✅ WIDGET BANNIÈRE PUB CIBLÉE
  Widget _buildAdBanner() {
    if (_isLoadingAd || _contextualAd == null) {
      return const SizedBox.shrink();
    }
    String adUrl = _constructUrl(_contextualAd!['imageUrl']);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade300, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.amber.shade300,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(9),
                bottomRight: Radius.circular(10),
              ),
            ),
            child: const Text(
              "OFFRE PARTENAIRE",
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(10),
            ),
            child: Image.network(
              adUrl,
              height: 120,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        ],
      ),
    );
  }

  // ✅ WIDGET RESPONSABILITÉ MATÉRIAUX
  Widget _buildResponsibilityCard() {
    bool isArtisan = _job['materialsProvidedBy'] == 'ARTISAN';
    return Container(
      padding: const EdgeInsets.all(15),
      margin: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Icon(
            isArtisan ? Icons.inventory : Icons.shopping_basket,
            color: Colors.blueAccent,
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Matériaux & Fournitures",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                Text(
                  isArtisan
                      ? "Fournis par l'artisan (Clé en main)"
                      : "Fournis par le client",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ✅ AFFICHAGE INTELLIGENT DESCRIPTIF POUR LES DEMANDES DE DEVIS
  Widget _buildDescriptionSection() {
    final String rawDescription = _job['description'] ?? '';
    final bool isDevis =
        _job['jobType']?.toString().toUpperCase() == 'DEVIS';

    // Cas général : comportement existant
    if (!isDevis || !rawDescription.contains('[DEMANDE DE DEVIS STRUCTURÉE]')) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Description:",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            rawDescription.isEmpty ? "Pas de description" : rawDescription,
            style: const TextStyle(fontSize: 16),
          ),
        ],
      );
    }

    // Parsing simple basé sur les marqueurs que nous avons définis
    String structured = '';
    String descriptionLibre = '';
    String notes = '';

    try {
      final parts = rawDescription.split('[Description libre]');
      if (parts.isNotEmpty) {
        structured = parts[0]
            .replaceFirst('[DEMANDE DE DEVIS STRUCTURÉE]', '')
            .trim();
      }
      if (parts.length > 1) {
        final subParts = parts[1].split('[Notes supplémentaires]');
        descriptionLibre = subParts[0].trim();
        if (subParts.length > 1) {
          notes = subParts[1].trim();
        }
      }
    } catch (_) {
      // En cas de problème de parsing, on affiche le texte brut
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Description:",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(rawDescription, style: const TextStyle(fontSize: 16)),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Résumé de votre demande de devis",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        if (structured.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.blueGrey.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              structured,
              style: const TextStyle(fontSize: 14, height: 1.3),
            ),
          ),
        const SizedBox(height: 12),
        if (descriptionLibre.isNotEmpty) ...[
          const Text(
            "Description détaillée",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(descriptionLibre, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 12),
        ],
        if (notes.isNotEmpty) ...[
          const Text(
            "Notes supplémentaires",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(notes, style: const TextStyle(fontSize: 15)),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // --- LOGIQUE IDENTIFICATION (PRÉSERVÉE) ---
    String myId = widget.currentUserId.toString();
    String? ownerId =
        _job['clientId']?.toString() ?? _job['client']?['id']?.toString();
    bool isMyJob = (ownerId == myId);
    bool amITheWorker =
        widget.isArtisan && (_currentArtisanId?.toString() == myId);
    bool isOpen = _currentStatus == 'OPEN';
    bool isTaken = _currentStatus == 'TAKEN';

    // Connexion au socket pour le client (suivi de l'artisan)
    if (isTaken && isMyJob) {
      _connectLocationSocket();
    }

    // Démarrage du suivi GPS côté artisan lorsqu'il a accepté ce chantier
    if (isTaken && amITheWorker && widget.isArtisan) {
      _startArtisanLocationTracking();
    }

    // GPS
    double? lat = double.tryParse(_job['latitude']?.toString() ?? '');
    double? lng = double.tryParse(_job['longitude']?.toString() ?? '');
    LatLng jobLocation = (lat != null && lng != null)
        ? LatLng(lat, lng)
        : const LatLng(34.020882, -6.841650);
    bool hasGps = (lat != null && lng != null && lat != 0);

    // Photos
    List<String> allImages = [];
    if (_job['photoUrls'] != null) {
      allImages = _job['photoUrls'] is List
          ? List<String>.from(_job['photoUrls'])
          : _job['photoUrls'].toString().split(',');
    }

    final String jobType = _job['jobType']?.toString().toUpperCase() ?? '';
    bool isUrgentJob = jobType == 'URGENCE';
    final bool isDevisJob = jobType == 'DEVIS';

    // Chargement paresseux des devis pour les demandes de devis côté client
    if (isMyJob && isDevisJob && !_quotesLoaded && !_isLoadingQuotes) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchQuotes();
      });
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.job['specialty'] ?? "Détail")),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // CARTE (PRÉSERVÉE)
            SizedBox(
              height: 250,
              width: double.infinity,
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: jobLocation,
                      initialZoom: 16.0,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
                      ),
                      MarkerLayer(
                        markers: [
                          // Position du chantier
                          Marker(
                            point: jobLocation,
                            width: 80,
                            height: 80,
                            child: Icon(
                              Icons.location_on,
                              color: hasGps ? Colors.red : Colors.grey,
                              size: 50,
                            ),
                          ),
                          // Position temps réel de l'artisan (visible côté client)
                          if (_artisanLiveLocation != null)
                            Marker(
                              point: _artisanLiveLocation!,
                              width: 80,
                              height: 80,
                              child: const Icon(
                                Icons.directions_walk,
                                color: Colors.blueAccent,
                                size: 40,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  if (hasGps)
                    Positioned(
                      bottom: 20,
                      right: 20,
                      child: FloatingActionButton.extended(
                        onPressed: () => _openMapRoute(lat, lng),
                        icon: const Icon(Icons.directions),
                        label: const Text("Itinéraire"),
                        backgroundColor: Colors.blue,
                      ),
                    ),
                ],
              ),
            ),

            if (_artisanLiveLocation != null &&
                _distanceKm != null &&
                _etaMinutes != null &&
                isTaken &&
                isMyJob)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.directions_car, color: Colors.blue),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          "Votre Professionnel est à "
                          "${_distanceKm!.toStringAsFixed(1)} km • "
                          "environ $_etaMinutes min en voiture",
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // OPTIONS PROPRIÉTAIRE (PRÉSERVÉES)
                  if (isMyJob) ...[
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _navigateToEdit,
                            icon: const Icon(Icons.edit),
                            label: const Text("Modifier"),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _deleteJob,
                            icon: const Icon(Icons.delete),
                            label: const Text("Supprimer"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 30),
                  ],

                  // TITRE & TYPE
                  Text(
                    _job['title'] ?? "Sans titre",
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isUrgentJob ? Colors.red[100] : Colors.blue[100],
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      isUrgentJob ? "URGENCE 🚨" : "STANDARD",
                      style: TextStyle(
                        color: isUrgentJob ? Colors.red : Colors.blue,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ✅ SECTION RESPONSABILITÉ MATÉRIAUX
                  _buildResponsibilityCard(),

                  // ✅ BANNIÈRE PUBLICITAIRE CIBLÉE
                  _buildAdBanner(),

                  _buildDescriptionSection(),

                  const SizedBox(height: 20),

                  // SECTION DEVIS CÔTÉ CLIENT (pour les demandes de devis)
                  if (isMyJob && isDevisJob) ...[
                    const Text(
                      "Devis reçus",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_isLoadingQuotes)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(8.0),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_quotes.isEmpty)
                      const Text(
                        "Aucun devis pour le moment. Les artisans peuvent encore répondre.",
                        style: TextStyle(color: Colors.grey),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _quotes.length,
                        itemBuilder: (context, index) {
                          final q = _quotes[index];
                          final String status = (q['status'] ?? '').toString();
                          final bool isAccepted = status == 'ACCEPTE';
                          final bool isPending = status == 'EN_ATTENTE';
                          final Color statusColor = isAccepted
                              ? Colors.green
                              : (isPending ? Colors.orange : Colors.grey);
                          final artisanName =
                              q['artisan']?['fullName'] ??
                              'Professionnel #${q['artisanId']}';

                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          artisanName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              statusColor.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          status,
                                          style: TextStyle(
                                            color: statusColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    "Montant : ${q['amount']} DH",
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                  Text(
                                    "Délai : ${q['delay']}",
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                  if ((q['conditions'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4.0),
                                      child: Text(
                                        q['conditions'],
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      if (isPending && !isTaken)
                                        ElevatedButton(
                                          onPressed: isLoading
                                              ? null
                                              : () => _acceptQuote(q['id']),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.green,
                                            foregroundColor: Colors.white,
                                          ),
                                          child: const Text("ACCEPTER"),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                    const SizedBox(height: 20),
                  ],

                  // MÉDIAS (PHOTOS / VIDÉO / AUDIO)
                  if (allImages.isNotEmpty) ...[
                    SizedBox(
                      height: 150,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: allImages.length,
                        itemBuilder: (context, index) => Container(
                          margin: const EdgeInsets.only(right: 10),
                          width: 200,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              _constructUrl(allImages[index]),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  if (_videoUrls.isNotEmpty) ...[
                    const Text(
                      "Vidéos :",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 48,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _videoUrls.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final bool isSelected = _currentVideoIndex == index;
                          return ChoiceChip(
                            label: Text('Vidéo ${index + 1}'),
                            selected: isSelected,
                            onSelected: (_) => _initVideo(index),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_isVideoInitialized && _chewieController != null)
                      AspectRatio(
                        aspectRatio: _videoPlayerController!.value.aspectRatio,
                        child: Chewie(controller: _chewieController!),
                      ),
                    const SizedBox(height: 20),
                  ],

                  if (_job['audioUrl'] != null) _buildAudioPlayer(),

                  // BOUTONS D'ACTION
                  if (widget.isArtisan &&
                      isOpen &&
                      _job['jobType']?.toString().toUpperCase() !=
                          'DEVIS') ...[
                    const SizedBox(height: 30),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: isLoading ? null : _acceptJob,
                        icon: const Icon(Icons.check, color: Colors.white),
                        label: const Text(
                          "ACCEPTER CE CHANTIER",
                          style: TextStyle(color: Colors.white, fontSize: 18),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                        ),
                      ),
                    ),
                  ] else if (widget.isArtisan &&
                      isOpen &&
                      _job['jobType']?.toString().toUpperCase() ==
                          'DEVIS') ...[
                    const SizedBox(height: 30),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => QuoteFormScreen(
                                jobId: _job['id'],
                                artisanId: widget.currentUserId,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.description,
                          color: Colors.white,
                        ),
                        label: const Text(
                          "RÉPONDRE AU DEVIS",
                          style: TextStyle(color: Colors.white, fontSize: 18),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                        ),
                      ),
                    ),
                  ],

                  if (isTaken) _buildTakenStatus(amITheWorker),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Widgets auxiliaires extraits pour la clarté
  Widget _buildAudioPlayer() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: Icon(
                  _isPlaying
                      ? Icons.pause_circle_filled
                      : Icons.play_circle_filled,
                  size: 50,
                  color: Colors.blue,
                ),
                onPressed: _toggleAudio,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isPlaying ? "Lecture..." : "Note vocale",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                    Text(
                      "${_formatDuration(_currentPosition)} / ${_formatDuration(_totalDuration)}",
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Slider(
            value: _currentPosition,
            min: 0.0,
            max: _totalDuration > 0 ? _totalDuration : 1.0,
            activeColor: Colors.blue,
            onChanged: (v) => _seekTo(v),
          ),
        ],
      ),
    );
  }

  Widget _buildTakenStatus(bool amITheWorker) {
    return Column(
      children: [
        const SizedBox(height: 30),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.green[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.green),
          ),
          child: Column(
            children: [
              const Text(
                "✅ Chantier Accepté !",
                style: TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 15),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: () =>
                        _makePhoneCall(widget.job['clientPhone'] ?? "000"),
                    icon: const Icon(Icons.phone),
                    label: const Text("Appeler"),
                  ),
                  ElevatedButton.icon(
                    onPressed: () =>
                        _openWhatsApp(widget.job['clientPhone'] ?? "000"),
                    icon: const Icon(Icons.message),
                    label: const Text("WhatsApp"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (amITheWorker)
          TextButton.icon(
            onPressed: isLoading ? null : _withdrawJob,
            icon: const Icon(Icons.cancel, color: Colors.red),
            label: const Text(
              "Se désister",
              style: TextStyle(color: Colors.red),
            ),
          ),
      ],
    );
  }
}
