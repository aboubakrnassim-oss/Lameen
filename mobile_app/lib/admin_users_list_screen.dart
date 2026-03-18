import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config.dart'; // ✅ Chemin relatif corrigé

class AdminUsersListScreen extends StatefulWidget {
  const AdminUsersListScreen({super.key});

  @override
  State<AdminUsersListScreen> createState() => _AdminUsersListScreenState();
}

class _AdminUsersListScreenState extends State<AdminUsersListScreen> {
  List<dynamic> _allUsers = [];
  List<dynamic> _filteredUsers = [];
  bool _isLoading = true;
  String _searchQuery = "";
  String _selectedRoleFilter = 'TOUS';

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      final response = await http.get(
        Uri.parse('${Config.baseUrl}/users'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        if (mounted) {
          setState(() {
            _allUsers = jsonDecode(response.body);
            _applyFilters();
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredUsers = _allUsers.where((user) {
        final String name = (user['fullName'] ?? "").toLowerCase();
        final String phone = (user['phoneNumber'] ?? "");
        final String query = _searchQuery.toLowerCase();

        final bool matchesSearch =
            name.contains(query) || phone.contains(query);

        bool matchesRole = true;
        if (_selectedRoleFilter == 'ARTISAN') {
          matchesRole = user['role'] == 'ARTISAN';
        }
        if (_selectedRoleFilter == 'CLIENT') {
          matchesRole = user['role'] == 'CLIENT';
        }
        if (_selectedRoleFilter == 'BLACKLISTED') {
          matchesRole = user['verificationStatus'] == 'BLACKLISTED';
        }

        return matchesSearch && matchesRole;
      }).toList();
    });
  }

  Future<void> _updateUserStatus(int id, String action) async {
    // Confirmation supplémentaire pour la suppression
    if (action == 'delete') {
      bool confirm = await _showConfirmDelete();
      if (!confirm) return;
    }

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    String url = '${Config.baseUrl}/users/$id';

    try {
      if (action == 'blacklist') {
        await http.patch(
          Uri.parse(url),
          headers: {
            'Content-Type': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'verificationStatus': 'BLACKLISTED'}),
        );
      } else if (action == 'delete') {
        await http.delete(
          Uri.parse(url),
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
        );
      }
      _fetchUsers();
    } catch (e) {
      debugPrint("Erreur action admin: $e");
    }
  }

  Future<bool> _showConfirmDelete() async {
    return await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text("Suppression définitive"),
            content: const Text(
              "Voulez-vous vraiment supprimer cet utilisateur ? Cette action est irréversible.",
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
  }

  void _showActionDialog(dynamic user) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                user['fullName'] ?? "Actions",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.block, color: Colors.orange),
              title: const Text("Mettre sur liste noire (Blacklist)"),
              onTap: () {
                Navigator.pop(context);
                _updateUserStatus(user['id'], 'blacklist');
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text(
                "Supprimer le compte",
                style: TextStyle(color: Colors.red),
              ),
              onTap: () {
                Navigator.pop(context);
                _updateUserStatus(user['id'], 'delete');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Gestion Utilisateurs"),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(110),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 5,
                ),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: "Rechercher par nom ou téléphone...",
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) {
                    _searchQuery = val;
                    _applyFilters();
                  },
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: ['TOUS', 'ARTISAN', 'CLIENT', 'BLACKLISTED'].map((
                    filter,
                  ) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(filter),
                        selected: _selectedRoleFilter == filter,
                        selectedColor:
                            Colors.blueAccent.withValues(alpha: 0.2),
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedRoleFilter = filter;
                              _applyFilters();
                            });
                          }
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _filteredUsers.isEmpty
          ? const Center(child: Text("Aucun utilisateur trouvé"))
          : ListView.builder(
              padding: const EdgeInsets.only(top: 10),
              itemCount: _filteredUsers.length,
              itemBuilder: (context, index) {
                final user = _filteredUsers[index];
                bool isBlacklisted =
                    user['verificationStatus'] == 'BLACKLISTED';
                bool isArtisan = user['role'] == 'ARTISAN';

                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isBlacklisted
                          ? Colors.grey
                          : (isArtisan
                                ? Colors.green.shade100
                                : Colors.blue.shade100),
                      child: Icon(
                        isArtisan ? Icons.engineering : Icons.person,
                        color: isBlacklisted
                            ? Colors.white
                            : (isArtisan ? Colors.green : Colors.blue),
                      ),
                    ),
                    title: Text(
                      user['fullName'] ?? "Utilisateur sans nom",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        decoration: isBlacklisted
                            ? TextDecoration.lineThrough
                            : null,
                        color: isBlacklisted ? Colors.grey : Colors.black,
                      ),
                    ),
                    subtitle: Text(
                      "${user['role']} • ${user['phoneNumber'] ?? 'Pas de numéro'}",
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.more_horiz),
                      onPressed: () => _showActionDialog(user),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
