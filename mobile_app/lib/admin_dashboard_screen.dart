import 'package:flutter/material.dart';
// ✅ Ajusté selon une structure standard lib/screens/admin/
import 'admin_users_list_screen.dart';
import 'admin_notifications_screen.dart';
import 'admin_ads_screen.dart';
import 'admin_verification_list_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _isLoading = true;
  int _pendingVerifications = 0;
  int _totalUsers = 0;
  int _totalArtisans = 0;

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    // Note: Ces routes devront être implémentées dans votre UsersController NestJS
    // Simulation pour l'interface utilisateur
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) {
      setState(() {
        _isLoading = false;
        _pendingVerifications = 5;
        _totalUsers = 120;
        _totalArtisans = 45;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Tableau de Bord Admin",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.blueAccent,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionTitle("Statistiques"),
                  const SizedBox(height: 10),
                  _buildStatsGrid(),
                  const SizedBox(height: 25),
                  _buildSectionTitle("Gestion des demandes"),
                  _buildMenuCard(
                    icon: Icons.verified_user,
                    title: "Vérifications en attente",
                    subtitle:
                        "$_pendingVerifications artisans attendent validation",
                    color: Colors.orange,
                    onTap: () => _navigateTo('VERIFICATIONS'),
                  ),
                  const SizedBox(height: 15),
                  _buildSectionTitle("Contrôle Utilisateurs"),
                  _buildMenuCard(
                    icon: Icons.people,
                    title: "Liste des Utilisateurs",
                    subtitle: "Rechercher, blacklister ou supprimer",
                    color: Colors.blue,
                    onTap: () => _navigateTo('USERS_LIST'),
                  ),
                  const SizedBox(height: 15),
                  _buildSectionTitle("Communication"),
                  _buildMenuCard(
                    icon: Icons.notifications_active,
                    title: "Envoyer une Notification",
                    subtitle: "Ciblage par ville, métier ou rôle",
                    color: Colors.purple,
                    onTap: () => _navigateTo(
                      'NOTIFICATIONS',
                    ), // ✅ Changé pour utiliser la navigation
                  ),
                  const SizedBox(height: 15),
                  _buildSectionTitle("Marketing"),
                  _buildMenuCard(
                    icon: Icons.ad_units,
                    title: "Gestion des Publicités",
                    subtitle: "Bannières accueil et partenaires",
                    color: Colors.green,
                    onTap: () => _navigateTo('ADS'),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Colors.black87,
      ),
    );
  }

  Widget _buildStatsGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      crossAxisSpacing: 10,
      children: [
        _buildStatItem("Total", "$_totalUsers", Colors.blue),
        _buildStatItem("Professionnels", "$_totalArtisans", Colors.green),
        _buildStatItem("En attente", "$_pendingVerifications", Colors.orange),
      ],
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 10,
        ),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  void _navigateTo(String route) {
    Widget targetScreen;
    switch (route) {
      case 'VERIFICATIONS':
        targetScreen = const AdminVerificationListScreen();
        break;
      case 'USERS_LIST':
        targetScreen = const AdminUsersListScreen();
        break;
      case 'NOTIFICATIONS':
        targetScreen = const AdminNotificationsScreen();
        break;
      case 'ADS':
        targetScreen = const AdminAdsScreen();
        break;
      default:
        return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => targetScreen),
    );
  }
}
