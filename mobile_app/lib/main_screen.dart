import 'package:flutter/material.dart';
import 'job_list_screen.dart';
import 'profile_screen.dart';
import 'translations.dart';
// ✅ Import du nouveau widget publicitaire
import '../widgets/ads_banner_widget.dart';

class MainScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  const MainScreen({super.key, required this.user});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  late bool isArtisan;
  late String userRole;
  String? userSpecialty;

  @override
  void initState() {
    super.initState();
    // Extraction des données pour le ciblage publicitaire
    userRole = widget.user['role'] ?? 'CLIENT';
    isArtisan = userRole == 'ARTISAN';
    userSpecialty = widget.user['specialty'];
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Construction des pages avec intégration des publicités sur l'onglet Marché
    final List<Widget> pages = [
      // 1. Onglet MARCHÉ / ANNONCES avec BANNIÈRE PUB
      Column(
        key: const ValueKey('tab_market'), // 👈 Conservé pour la stabilité
        children: [
          // ✅ Intégration de la régie publicitaire ciblée
          AdsBannerWidget(role: userRole, specialty: userSpecialty),
          // Le reste de l'écran Marché
          Expanded(
            child: JobListScreen(
              userId: widget.user['id'],
              isClientMode: !isArtisan,
              statusFilter: null,
            ),
          ),
        ],
      ),

      // 2. Onglet EN COURS
      JobListScreen(
        key: const ValueKey('tab_taken'),
        userId: widget.user['id'],
        isClientMode: !isArtisan,
        isArtisanHistory: true,
        statusFilter: 'TAKEN',
      ),

      // 3. Onglet HISTORIQUE
      JobListScreen(
        key: const ValueKey('tab_history'),
        userId: widget.user['id'],
        isClientMode: !isArtisan,
        isArtisanHistory: true,
        statusFilter: 'COMPLETED',
      ),

      // 4. PROFIL
      ProfileScreen(
        key: const ValueKey('tab_profile'),
        userId: widget.user['id'],
      ),
    ];

    return Scaffold(
      body: SafeArea(
        // On utilise SafeArea pour éviter que la pub ne touche l'encoche du téléphone
        child: pages[_selectedIndex],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        items: <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(isArtisan ? Icons.search : Icons.campaign),
            label: t(isArtisan ? 'market' : 'my_ads'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.handyman),
            label: t('in_progress'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.history),
            label: t('history'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.person),
            label: t('profile'),
          ),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: const Color(0xFF00B0FF),
        unselectedItemColor: Colors.grey,
        onTap: _onItemTapped,
      ),
    );
  }
}
