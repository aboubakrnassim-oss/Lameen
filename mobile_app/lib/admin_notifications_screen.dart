import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';

class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  String _selectedRole = 'TOUS';
  String _selectedCity = 'TOUTES';
  String _selectedSpecialty = 'TOUTES';
  bool _isSending = false;

  // Listes pour les filtres (À synchroniser avec vos données réelles)
  final List<String> _roles = ['TOUS', 'ARTISAN', 'CLIENT'];
  final List<String> _cities = [
    'TOUTES',
    'Casablanca',
    'Rabat',
    'Marrakech',
    'Tanger',
    'Agadir',
    'Fès',
  ];
  final List<String> _specialties = [
    'TOUTES',
    'Électricien',
    'Plombier',
    'Peintre',
    'Maçon',
    'Menuisier',
  ];

  Future<void> _sendNotification() async {
    if (_messageController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Le message ne peut pas être vide")),
      );
      return;
    }

    setState(() => _isSending = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      // Préparation des filtres pour le backend
      final Map<String, dynamic> filters = {};
      if (_selectedRole != 'TOUS') filters['role'] = _selectedRole;
      if (_selectedCity != 'TOUTES') filters['city'] = _selectedCity;
      if (_selectedSpecialty != 'TOUTES') {
        filters['specialty'] = _selectedSpecialty;
      }

      final response = await http.post(
        Uri.parse('${Config.baseUrl}/notifications/send-targeted'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'filters': filters,
          'title': _titleController.text.isEmpty
              ? "Annonce Officielle"
              : _titleController.text,
          'message': _messageController.text,
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final result = jsonDecode(response.body);
        _showSuccessDialog(result['recipientsCount'] ?? 0);
        _messageController.clear();
        _titleController.clear();
      } else {
        throw Exception("Erreur serveur");
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Erreur lors de l'envoi : $e")));
    } finally {
      setState(() => _isSending = false);
    }
  }

  void _showSuccessDialog(int count) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Icon(Icons.check_circle, color: Colors.green, size: 50),
        content: Text(
          "Notification envoyée avec succès à $count utilisateur(s).",
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Envoyer une Notification")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "1. Ciblez vos utilisateurs",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 15),
            _buildFilterDropdown(
              "Rôle",
              _selectedRole,
              _roles,
              (val) => setState(() => _selectedRole = val!),
            ),
            _buildFilterDropdown(
              "Ville",
              _selectedCity,
              _cities,
              (val) => setState(() => _selectedCity = val!),
            ),
            // Afficher spécialité uniquement si on cible les artisans
            if (_selectedRole == 'ARTISAN' || _selectedRole == 'TOUS')
              _buildFilterDropdown(
                "Spécialité",
                _selectedSpecialty,
                _specialties,
                (val) => setState(() => _selectedSpecialty = val!),
              ),

            const SizedBox(height: 30),
            const Text(
              "2. Rédigez le message",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: "Titre (Optionnel)",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _messageController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: "Écrivez votre message ici...",
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: _isSending ? null : _sendNotification,
                icon: _isSending
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Icon(Icons.send),
                label: Text(
                  _isSending ? "Envoi en cours..." : "Diffuser la notification",
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterDropdown(
    String label,
    String value,
    List<String> items,
    ValueChanged<String?> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        items: items
            .map((item) => DropdownMenuItem(value: item, child: Text(item)))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }
}
