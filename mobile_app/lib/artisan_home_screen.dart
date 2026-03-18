import 'package:flutter/material.dart';
import 'package:http/http.dart' as http; // Import nécessaire
import 'dart:convert';
import 'job_list_screen.dart';
import 'job_detail_screen.dart'; // Import nécessaire
import 'profile_screen.dart';
import 'translations.dart';

class ArtisanHomeScreen extends StatefulWidget {
  final int userId;
  const ArtisanHomeScreen({super.key, required this.userId});

  @override
  State<ArtisanHomeScreen> createState() => _ArtisanHomeScreenState();
}

class _ArtisanHomeScreenState extends State<ArtisanHomeScreen> {
  int _currentIndex = 0;
  // ⚠️ TON IP
  final String baseUrl = 'http://192.168.1.125:3000';

  // Widget personnalisé pour "Mes Chantiers"
  Widget _buildMyWorksList() {
    return FutureBuilder(
      future: http.get(Uri.parse('$baseUrl/jobs/artisan/${widget.userId}')),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text("Erreur de chargement"));
        }

        List<dynamic> myJobs = [];
        if (snapshot.data != null && snapshot.data!.statusCode == 200) {
          myJobs = json.decode(snapshot.data!.body);
        }

        if (myJobs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.handyman_outlined,
                  size: 60,
                  color: Colors.grey,
                ),
                const SizedBox(height: 10),
                Text(
                  currentLanguage == 'ar'
                      ? "لم تقبل أي عرض بعد"
                      : "Aucun chantier accepté",
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          itemCount: myJobs.length,
          itemBuilder: (context, index) {
            final job = myJobs[index];
            return Card(
              margin: const EdgeInsets.all(10),
              child: ListTile(
                title: Text(job['title']),
                subtitle: Text(job['city']),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  // On ouvre le détail (qui affichera directement les boutons contact)
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (c) => JobDetailScreen(
                        job: job,
                        currentUserId: widget.userId,
                        isArtisan: true,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      // 1. OFFRES (Marché)
      JobListScreen(userId: widget.userId, isClientMode: false),

      // 2. MES CHANTIERS (Dynamique maintenant)
      Scaffold(
        appBar: AppBar(
          title: Text(currentLanguage == 'ar' ? "أوراشي" : "Mes Chantiers"),
        ),
        body: _buildMyWorksList(),
      ),

      // 3. PROFIL
      ProfileScreen(userId: widget.userId),
    ];

    return Scaffold(
      body: pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: const Color(0xFF00B0FF),
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          setState(() => _currentIndex = index);
        },
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.list),
            label: currentLanguage == 'ar' ? "العروض" : "Offres",
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.handyman),
            label: currentLanguage == 'ar' ? "أوراشي" : "Chantiers",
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
