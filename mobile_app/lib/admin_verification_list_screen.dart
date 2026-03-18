import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config.dart';

class AdminVerificationListScreen extends StatefulWidget {
  const AdminVerificationListScreen({super.key});

  @override
  State<AdminVerificationListScreen> createState() =>
      _AdminVerificationListScreenState();
}

class _AdminVerificationListScreenState
    extends State<AdminVerificationListScreen> {
  List<dynamic> _pendingUsers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchPendingUsers();
  }

  Future<void> _fetchPendingUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      final response = await http.get(
        Uri.parse('${Config.baseUrl}/users/pending'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          _pendingUsers = jsonDecode(response.body);
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Erreur de récupération: $e");
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Demandes de vérification")),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _pendingUsers.isEmpty
          ? const Center(child: Text("Aucune demande en attente"))
          : ListView.builder(
              itemCount: _pendingUsers.length,
              itemBuilder: (context, index) {
                final user = _pendingUsers[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  elevation: 2,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.blue.shade100,
                      child: const Icon(Icons.person, color: Colors.blue),
                    ),
                    title: Text(
                      user['fullName'] ?? "Inconnu",
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      "ID: ${user['id']} • ${user['phoneNumber'] ?? 'Sans numéro'}",
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () => _openDetail(user),
                  ),
                );
              },
            ),
    );
  }

  void _openDetail(dynamic user) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            VerificationDetailScreen(user: user, onAction: _fetchPendingUsers),
      ),
    );
  }
}

// --- ÉCRAN DE DÉTAIL ET VALIDATION ---

class VerificationDetailScreen extends StatelessWidget {
  final dynamic user;
  final VoidCallback onAction;

  const VerificationDetailScreen({
    super.key,
    required this.user,
    required this.onAction,
  });

  void _processUser(BuildContext context, bool approve) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      // Utilisation des routes NestJS correspondantes
      String url = approve
          ? '${Config.baseUrl}/users/${user['id']}/approve'
          : '${Config.baseUrl}/users/${user['id']}/reject';

      final response = await http.patch(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        onAction(); // Rafraîchir la liste parente
        if (context.mounted) {
          Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                approve
                    ? "Professionnel approuvé ! ✅"
                    : "Demande rejetée ❌",
              ),
              backgroundColor: approve ? Colors.green : Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Erreur lors du traitement: $e");
    }
  }

  Widget _buildDocImage(String title, String? filename) {
    if (filename == null || filename.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          "$title : Non fourni",
          style: const TextStyle(
            color: Colors.grey,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }

    // Nettoyage robuste de l'URL pour éviter les doubles slashes
    String cleanBaseUrl = Config.baseUrl.split('/api')[0];
    String url = '$cleanBaseUrl/uploads/verification_docs/$filename';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            url,
            width: double.infinity,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return const Center(child: CircularProgressIndicator());
            },
            errorBuilder: (c, e, s) => Container(
              height: 150,
              width: double.infinity,
              color: Colors.grey.shade200,
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.broken_image, color: Colors.grey, size: 40),
                  Text(
                    "Image introuvable sur le serveur",
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 40),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(user['fullName'] ?? "Détail")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildDocImage("Selfie avec CIN", user['docSelfieUrl']),
            _buildDocImage("CIN Recto", user['docCinRectoUrl']),
            _buildDocImage("CIN Verso", user['docCinVersoUrl']),
            _buildDocImage(
              "Justificatif Atelier / Bureau",
              user['docWorkshopUrl'],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _processUser(context, false),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                      foregroundColor: Colors.red,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    child: const Text("REJETER"),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _processUser(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    child: const Text("APPROUVER"),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
