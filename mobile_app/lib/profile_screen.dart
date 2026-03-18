import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'config.dart';
import 'translations.dart';
import 'login_screen.dart';
import 'language_screen.dart';
import 'verification_screen.dart';
import 'admin_dashboard_screen.dart';

// --- CLASSE UTILITAIRE ---
class PortfolioItem {
  final dynamic content;
  final bool isVideo;
  PortfolioItem({required this.content, this.isVideo = false});
}

class ProfileScreen extends StatefulWidget {
  final int userId;
  const ProfileScreen({super.key, required this.userId});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with TickerProviderStateMixin {
  // --- ETATS ---
  String _fullName = "Chargement...";
  String? _userRole;
  String _verificationStatus = 'UNVERIFIED';
  bool _isLoadingProfile = true;

  // Données Profil
  String _description = "Aucune description pour le moment.";
  List<String> _specialties = [];
  List<String> _cities = [];

  // Portfolio
  final List<PortfolioItem> _portfolioItems = [];

  // Avis & Notes
  double _averageRating = 0.0;
  int _totalReviews = 0;
  List<dynamic> _reviews = [];

  // Moyennes par critère
  double _ratingQuality = 0.0;
  double _ratingDeadlines = 0.0;
  double _ratingCleanliness = 0.0;
  double _ratingAttitude = 0.0;

  // Gestion des Onglets
  late TabController _tabController;
  int _selectedTabIndex = 0;

  final ImagePicker _picker = ImagePicker();
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() => _selectedTabIndex = _tabController.index);
      }
    });

    _loadUserProfile();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('token');

    try {
      final response = await http.get(
        Uri.parse('${Config.baseUrl}/users/${widget.userId}'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (mounted) {
          setState(() {
            _fullName = data['fullName'] ?? "Utilisateur #${widget.userId}";
            _userRole = data['role'];
            _verificationStatus = data['verificationStatus'] ?? 'UNVERIFIED';

            _specialties = data['specialties'] != null
                ? List<String>.from(
                    data['specialties'] is List
                        ? data['specialties']
                        : data['specialties'].toString().split(','),
                  )
                : [];
            _cities = data['cities'] != null
                ? List<String>.from(
                    data['cities'] is List
                        ? data['cities']
                        : data['cities'].toString().split(','),
                  )
                : [];
            if (data['description'] != null) _description = data['description'];

            _portfolioItems.clear();
            if (data['portfolio'] != null) {
              List<String> files = List<String>.from(
                data['portfolio'] is List
                    ? data['portfolio']
                    : data['portfolio'].toString().split(','),
              );
              for (var f in files) {
                if (f.trim().isNotEmpty) {
                  String ext = f.toLowerCase();
                  bool isVid =
                      ext.endsWith('.mp4') ||
                      ext.endsWith('.mov') ||
                      ext.endsWith('.mpeg') ||
                      ext.endsWith('.avi') ||
                      ext.endsWith('.mkv') ||
                      ext.endsWith('.webm') ||
                      ext.endsWith('.3gp');
                  _portfolioItems.add(
                    PortfolioItem(content: f.trim(), isVideo: isVid),
                  );
                }
              }
            }

            _averageRating = (data['averageRating'] ?? 0.0).toDouble();
            _totalReviews = data['totalReviews'] ?? 0;
            _reviews = data['reviews'] ?? [];

            _ratingQuality = (data['ratingQuality'] ?? 0.0).toDouble();
            _ratingDeadlines = (data['ratingDeadlines'] ?? 0.0).toDouble();
            _ratingCleanliness = (data['ratingCleanliness'] ?? 0.0).toDouble();
            _ratingAttitude = (data['ratingAttitude'] ?? 0.0).toDouble();

            _isLoadingProfile = false;
            _tabController.index = _selectedTabIndex;
          });
        }
      } else {
        _loadFromCache(prefs);
      }
    } catch (e) {
      _loadFromCache(prefs);
    }
  }

  void _loadFromCache(SharedPreferences prefs) {
    if (mounted) {
      setState(() {
        _fullName =
            prefs.getString('fullName') ?? "Professionnel #${widget.userId}";
        _userRole = prefs.getString('role');
        _isLoadingProfile = false;
      });
    }
  }

  // --- ACTIONS ---
  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _openSettings() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        // ✅ ACCÈS CONDITIONNEL ADMIN/SUPER_ADMIN
        bool isAdmin =
            _userRole?.toUpperCase() == 'ADMIN' ||
            _userRole?.toUpperCase() == 'SUPER_ADMIN';

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Paramètres",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(t('change_language')),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (c) => const LanguageScreen()),
                  ).then((val) {
                    if (val == true) setState(() {});
                  });
                },
              ),

              // ✅ BOUTON ESPACE ADMIN (Indispensable pour la gestion marocaine)
              if (isAdmin) ...[
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.admin_panel_settings,
                    color: Colors.blueAccent,
                  ),
                  title: const Text(
                    "Tableau de Bord Admin",
                    style: TextStyle(
                      color: Colors.blueAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: const Text(
                    "Gérer les chantiers, pubs et utilisateurs",
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Colors.blueAccent,
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (c) => const AdminDashboardScreen(),
                      ),
                    );
                  },
                ),
              ],

              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text(
                  "Déconnexion",
                  style: TextStyle(color: Colors.red),
                ),
                onTap: _logout,
              ),
            ],
          ),
        );
      },
    );
  }

  void _editDescription() {
    TextEditingController controller = TextEditingController(
      text: _description,
    );
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Modifier 'Infos'"),
        content: TextField(
          controller: controller,
          maxLines: 5,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Annuler"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!mounted) return;
              final navigator = Navigator.of(context);
              final prefs = await SharedPreferences.getInstance();
              final token = prefs.getString('token');
              final response = await http.patch(
                Uri.parse('${Config.baseUrl}/users/${widget.userId}'),
                headers: {
                  'Content-Type': 'application/json',
                  if (token != null) 'Authorization': 'Bearer $token',
                },
                body: jsonEncode({'description': controller.text.trim()}),
              );
              if (!mounted) return;
              navigator.pop();
              if (response.statusCode == 200) {
                _loadUserProfile();
              }
            },
            child: const Text("Enregistrer"),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(String filename) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Supprimer le média"),
        content: const Text("Voulez-vous vraiment supprimer cet élément ?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Annuler"),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deletePortfolioItem(filename);
            },
            child: const Text("Supprimer", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _deletePortfolioItem(String filename) async {
    setState(() {
      _isLoadingProfile = true;
      _selectedTabIndex = 2;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      final response = await http.delete(
        Uri.parse(
          '${Config.baseUrl}/users/${widget.userId}/portfolio/$filename',
        ),
        headers: {if (token != null) 'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) await _loadUserProfile();
    } catch (e) {
      await _loadUserProfile();
    }
  }

  void _playVideo(dynamic content) {
    String cleanBaseUrl = Config.baseUrl
        .replaceAll(RegExp(r'/api$'), '')
        .replaceAll(RegExp(r'/$'), '');
    String videoUrl = '$cleanBaseUrl/uploads/portfolio/$content';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenVideoPlayer(videoUrl: videoUrl),
      ),
    );
  }

  void _goToVerification() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VerificationScreen(userId: widget.userId),
      ),
    );
  }

  Widget _buildPulseButton() {
    bool isArtisan = _userRole?.toUpperCase() == 'ARTISAN';
    if (!isArtisan) return const SizedBox.shrink();
    if (_verificationStatus == 'VERIFIED') {
      return const Chip(
        label:
            Text("Professionnel Vérifié", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.green,
        avatar: Icon(Icons.check_circle, color: Colors.white),
      );
    }
    if (_verificationStatus == 'PENDING') {
      return const Chip(
        label: Text(
          "Vérification en cours",
          style: TextStyle(color: Colors.orange),
        ),
        backgroundColor: Colors.white,
        side: BorderSide(color: Colors.orange),
      );
    }

    return ScaleTransition(
      scale: _pulseAnimation,
      child: ElevatedButton.icon(
        onPressed: _goToVerification,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.deepOrange,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        icon: const Icon(Icons.verified_user, size: 20),
        label: Text(t('get_verified_badge')),
      ),
    );
  }

  // --- UI ONGLETS ---

  Widget _buildTabInfo() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "À propos",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.blueAccent),
                onPressed: _editDescription,
              ),
            ],
          ),
          Text(_description),
          const SizedBox(height: 25),
          const Text(
            "Spécialités",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: _specialties
                .map((s) => Chip(label: Text(s.trim())))
                .toList(),
          ),
          const SizedBox(height: 25),
          const Text(
            "Zones d'intervention",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: _cities
                .map(
                  (c) => Chip(
                    avatar: const Icon(Icons.location_on, size: 16),
                    label: Text(c.trim()),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRatingLine(String label, double rating) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
            ),
          ),
          Expanded(
            flex: 5,
            child: LinearProgressIndicator(
              value: rating / 5,
              backgroundColor: Colors.grey.shade200,
              color: Colors.amber,
              minHeight: 8,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            rating.toStringAsFixed(1),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildTabReviews() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.amber.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Column(
                    children: [
                      Text(
                        _averageRating.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber,
                        ),
                      ),
                      Row(
                        children: List.generate(
                          5,
                          (index) => Icon(
                            index < _averageRating.round()
                                ? Icons.star
                                : Icons.star_border,
                            color: Colors.amber,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        "$_totalReviews avis au total",
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 10),
              _buildRatingLine("Qualité", _ratingQuality),
              _buildRatingLine("Délais", _ratingDeadlines),
              _buildRatingLine("Propreté", _ratingCleanliness),
              _buildRatingLine("Attitude", _ratingAttitude),
            ],
          ),
        ),
        const SizedBox(height: 25),
        const Text(
          "Derniers commentaires",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const Divider(),
        if (_reviews.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: Text(
                "Aucun avis détaillé pour le moment.",
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Colors.grey,
                ),
              ),
            ),
          )
        else
          ..._reviews.map(
            (review) => Card(
              margin: const EdgeInsets.symmetric(vertical: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: Colors.grey.shade100),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          review['reviewerName'] ?? "Client",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          review['date'] ?? "",
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: List.generate(
                        5,
                        (i) => Icon(
                          i < (review['rating'] ?? 0)
                              ? Icons.star
                              : Icons.star_border,
                          color: Colors.amber,
                          size: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      review['comment'] ?? "",
                      style: const TextStyle(color: Colors.black87),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTabPortfolio() {
    return GridView.builder(
      key: PageStorageKey('portfolio_grid_${_portfolioItems.length}'),
      padding: const EdgeInsets.all(10),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: _portfolioItems.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return InkWell(
            onTap: _showAddPortfolioDialog,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.blueAccent),
              ),
              child: const Icon(
                Icons.add_circle,
                size: 40,
                color: Colors.blueAccent,
              ),
            ),
          );
        }

        final item = _portfolioItems[index - 1];
        String cleanBaseUrl = Config.baseUrl
            .replaceAll(RegExp(r'/api$'), '')
            .replaceAll(RegExp(r'/$'), '');
        String url = '$cleanBaseUrl/uploads/portfolio/${item.content}';

        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                onTap: item.isVideo ? () => _playVideo(item.content) : null,
                child: item.isVideo
                    ? VideoThumbnailWidget(videoUrl: url)
                    : Image.network(
                        url,
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) =>
                            const Icon(Icons.broken_image),
                      ),
              ),
              Positioned(
                top: 5,
                right: 5,
                child: GestureDetector(
                  onTap: () => _confirmDelete(item.content),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.delete,
                      color: Colors.redAccent,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAddPortfolioDialog() {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext bc) {
        return SafeArea(
          child: Wrap(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Ajouter une Photo'),
                onTap: () {
                  Navigator.pop(context);
                  _pickMedia(ImageSource.gallery, isVideo: false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.videocam),
                title: const Text('Ajouter une Vidéo'),
                onTap: () {
                  Navigator.pop(context);
                  _pickMedia(ImageSource.gallery, isVideo: true);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickMedia(ImageSource source, {required bool isVideo}) async {
    XFile? file = isVideo
        ? await _picker.pickVideo(source: source)
        : await _picker.pickImage(source: source, imageQuality: 80);
    if (file != null) {
      setState(() => _selectedTabIndex = 2);
      await _uploadToPortfolio(File(file.path), isVideo);
    }
  }

  Future<void> _uploadToPortfolio(File file, bool isVideo) async {
    setState(() => _isLoadingProfile = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${Config.baseUrl}/users/${widget.userId}/portfolio'),
      );
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('file', file.path));
      var res = await request.send();
      if (res.statusCode == 201 || res.statusCode == 200) {
        await _loadUserProfile();
      } else {
        setState(() => _isLoadingProfile = false);
      }
    } catch (e) {
      setState(() => _isLoadingProfile = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingProfile) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.settings),
                    onPressed: _openSettings,
                  ),
                  const Text(
                    "Mon Profil",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),
            const CircleAvatar(
              radius: 45,
              backgroundColor: Colors.blueAccent,
              child: CircleAvatar(
                radius: 42,
                backgroundColor: Colors.white,
                child: Icon(Icons.person, size: 50, color: Colors.blueAccent),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _fullName,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            if (_userRole?.toUpperCase() == 'ARTISAN') ...[
              const Text("Professionnel", style: TextStyle(color: Colors.grey)),
              const SizedBox(height: 10),
              _buildPulseButton(),
            ],
            const SizedBox(height: 20),
            TabBar(
              controller: _tabController,
              labelColor: Colors.blueAccent,
              unselectedLabelColor: Colors.grey,
              indicatorColor: Colors.blueAccent,
              tabs: const [
                Tab(text: "Infos"),
                Tab(text: "Notes"),
                Tab(text: "Portfolio"),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildTabInfo(),
                  _buildTabReviews(),
                  _buildTabPortfolio(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================================================================
// CLASSES VIDÉO
// =========================================================================

class VideoThumbnailWidget extends StatefulWidget {
  final String videoUrl;
  const VideoThumbnailWidget({super.key, required this.videoUrl});
  @override
  State<VideoThumbnailWidget> createState() => _VideoThumbnailWidgetState();
}

class _VideoThumbnailWidgetState extends State<VideoThumbnailWidget> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;
  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize().then((_) {
        if (mounted) setState(() => _isInitialized = true);
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        VideoPlayer(_controller),
        Container(color: Colors.black26),
        const Center(
          child: Icon(Icons.play_circle_fill, color: Colors.white, size: 40),
        ),
      ],
    );
  }
}

class FullScreenVideoPlayer extends StatefulWidget {
  final String videoUrl;
  const FullScreenVideoPlayer({super.key, required this.videoUrl});
  @override
  State<FullScreenVideoPlayer> createState() => _FullScreenVideoPlayerState();
}

class _FullScreenVideoPlayerState extends State<FullScreenVideoPlayer> {
  late VideoPlayerController _videoPlayerController;
  ChewieController? _chewieController;
  @override
  void initState() {
    super.initState();
    _videoPlayerController =
        VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
          ..initialize().then((_) {
            setState(
              () => _chewieController = ChewieController(
                videoPlayerController: _videoPlayerController,
                autoPlay: true,
                aspectRatio: _videoPlayerController.value.aspectRatio,
              ),
            );
          });
  }

  @override
  void dispose() {
    _videoPlayerController.dispose();
    _chewieController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: _chewieController != null
            ? Chewie(controller: _chewieController!)
            : const CircularProgressIndicator(),
      ),
    );
  }
}
