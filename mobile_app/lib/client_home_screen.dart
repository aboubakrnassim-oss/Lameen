import 'package:flutter/material.dart';
import 'job_list_screen.dart';
import 'profile_screen.dart';
import 'translations.dart';
import 'notifications_screen.dart';
import 'artisan_directory_screen.dart';

class ClientHomeScreen extends StatefulWidget {
  final int userId;
  const ClientHomeScreen({super.key, required this.userId});

  @override
  State<ClientHomeScreen> createState() => _ClientHomeScreenState();
}

class _ClientHomeScreenState extends State<ClientHomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    // Liste des écrans correspondants aux onglets
    final List<Widget> pages = [
      // Onglet 1 : Mes Annonces
      JobListScreen(userId: widget.userId, isClientMode: true),

      // Onglet 2 : Annuaire Artisans
      ArtisanDirectoryScreen(),

      // Onglet 3 : Profil
      ProfileScreen(userId: widget.userId),
    ];

    // Titres dynamiques selon l'onglet sélectionné
    final List<String> titles = [
      currentLanguage == 'ar' ? "إعلاناتي" : "Mes annonces",
      currentLanguage == 'ar' ? "دليل الحرفيين" : "Annuaire",
      currentLanguage == 'ar' ? "حسابي" : "Profil",
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          titles[_currentIndex],
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: const Color(0xFF00B0FF),
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
        actions: [
          // 🔔 BOUTON NOTIFICATIONS
          IconButton(
            icon: const Icon(Icons.notifications),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      NotificationsScreen(currentUserId: widget.userId),
                ),
              );
            },
          ),
          const SizedBox(width: 10),
        ],
      ),

      body: pages[_currentIndex],

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: const Color(0xFF00B0FF),
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.list_alt),
            label: currentLanguage == 'ar' ? "إعلاناتي" : "Mes annonces",
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.search),
            label: currentLanguage == 'ar' ? "دليل الحرفيين" : "Annuaire",
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.person),
            label: currentLanguage == 'ar' ? "حسابي" : "Profil",
          ),
        ],
      ),
    );
  }
}
