import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'config.dart'; // ✅ Import Config

class NotificationsScreen extends StatefulWidget {
  final int currentUserId;
  const NotificationsScreen({super.key, required this.currentUserId});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final String baseUrl = Config.baseUrl; // ✅ Utilisation de l'IP centralisée
  List<dynamic> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
  }

  Future<void> _fetchNotifications() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/notifications/${widget.currentUserId}'),
      );
      if (response.statusCode == 200) {
        setState(() {
          _notifications = jsonDecode(response.body);
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Erreur notifs: $e");
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead(int id, int index) async {
    try {
      await http.patch(Uri.parse('$baseUrl/notifications/$id/read'));
      setState(() {
        _notifications[index]['isRead'] = true;
      });
    } catch (e) {
      debugPrint("Erreur read: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Notifications")),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
          ? const Center(
              child: Text(
                "Aucune notification",
                style: TextStyle(color: Colors.grey),
              ),
            )
          : ListView.separated(
              itemCount: _notifications.length,
              separatorBuilder: (c, i) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final notif = _notifications[index];
                bool isRead = notif['isRead'] ?? false;

                return ListTile(
                  tileColor: isRead ? Colors.white : Colors.blue[50],
                  leading: Icon(
                    isRead
                        ? Icons.notifications_none
                        : Icons.notifications_active,
                    color: isRead ? Colors.grey : Colors.blue,
                  ),
                  title: Text(
                    notif['title'],
                    style: TextStyle(
                      fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 5),
                      Text(notif['message']),
                      const SizedBox(height: 5),
                      Text(
                        notif['createdAt']
                            .toString()
                            .substring(0, 16)
                            .replaceAll('T', ' '),
                        style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                  onTap: () {
                    if (!isRead) _markAsRead(notif['id'], index);
                  },
                );
              },
            ),
    );
  }
}
