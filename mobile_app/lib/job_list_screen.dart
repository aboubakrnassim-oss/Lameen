import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'add_job_screen.dart';
import 'job_detail_screen.dart';
import 'translations.dart';
import 'config.dart'; // ✅ Import Config

class JobListScreen extends StatefulWidget {
  final int userId;
  final bool isClientMode;
  final bool isArtisanHistory;
  final String? statusFilter;

  const JobListScreen({
    super.key,
    required this.userId,
    this.isClientMode = false,
    this.isArtisanHistory = false,
    this.statusFilter,
  });

  @override
  State<JobListScreen> createState() => _JobListScreenState();
}

class _JobListScreenState extends State<JobListScreen> {
  List<dynamic> jobs = [];
  bool isLoading = true;
  final String baseUrl = Config.baseUrl; // ✅ IP Centralisée

  @override
  void initState() {
    super.initState();
    _fetchJobs();
  }

  Future<void> _fetchJobs() async {
    try {
      String endpoint;
      if (widget.isClientMode) {
        endpoint = '$baseUrl/jobs?clientId=${widget.userId}';
      } else if (widget.isArtisanHistory) {
        endpoint = '$baseUrl/jobs/artisan/${widget.userId}';
      } else {
        endpoint = '$baseUrl/jobs?artisanId=${widget.userId}';
      }

      final response = await http.get(Uri.parse(endpoint));

      if (response.statusCode == 200) {
        List<dynamic> allJobs = json.decode(response.body).reversed.toList();
        List<dynamic> filteredJobs = [];

        if (widget.statusFilter != null) {
          filteredJobs = allJobs
              .where((j) => j['status'] == widget.statusFilter)
              .toList();
        } else {
          if (widget.isClientMode) {
            filteredJobs =
                allJobs.where((j) => j['status'] != 'COMPLETED').toList();
          } else {
            filteredJobs = allJobs;
          }
        }

        // Filtrer côté artisan par villes configurées, si disponibles
        List<dynamic> finalJobs = filteredJobs;
        if (!widget.isClientMode && !widget.isArtisanHistory) {
          try {
            final userResp =
                await http.get(Uri.parse('$baseUrl/users/${widget.userId}'));
            if (userResp.statusCode == 200) {
              final user = json.decode(userResp.body) as Map<String, dynamic>;
              List<String> artisanCities = [];
              if (user['cities'] != null) {
                if (user['cities'] is List) {
                  artisanCities = List<String>.from(user['cities']);
                } else {
                  artisanCities =
                      user['cities'].toString().split(',').map((e) => e.trim()).toList();
                }
              } else if (user['city'] != null) {
                artisanCities = [user['city'].toString()];
              }

              if (artisanCities.isNotEmpty) {
                finalJobs = filteredJobs.where((j) {
                  final jobCity = (j['city'] ?? '').toString();
                  return artisanCities.contains(jobCity);
                }).toList();
              }
            }
          } catch (e) {
            debugPrint('Erreur filtre villes artisan: $e');
          }
        }

        if (!mounted) return;
        setState(() {
          jobs = finalJobs;
          isLoading = false;
        });
      } else {
        if (mounted) setState(() => isLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      debugPrint("Erreur fetch: $e");
    }
  }

  Color _getTypeColor(String? type) {
    switch (type) {
      case 'URGENCE':
        return Colors.red;
      case 'APPEL_OFFRE':
        return Colors.purple;
      default:
        return Colors.blue;
    }
  }

  String _getTypeLabel(String? type) {
    switch (type) {
      case 'URGENCE':
        return currentLanguage == 'ar' ? "مستعجل" : "URGENCE";
      case 'APPEL_OFFRE':
        return currentLanguage == 'ar' ? "مناقصة" : "APPEL OFFRE";
      default:
        return currentLanguage == 'ar' ? "طلب ثمن" : "DEVIS";
    }
  }

  // ✅ Méthode helper pour construire l'URL de l'image proprement
  String _getImageUrl(String filename) {
    return '$baseUrl/uploads/$filename';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],

      floatingActionButton: (widget.isClientMode && widget.statusFilter == null)
          ? FloatingActionButton.extended(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AddJobScreen(clientId: widget.userId),
                  ),
                );
                _fetchJobs();
              },
              label: Text(t('publish')),
              icon: const Icon(Icons.add),
              backgroundColor: const Color(0xFF00B0FF),
            )
          : null,

      body: RefreshIndicator(
        onRefresh: _fetchJobs,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : jobs.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.folder_open, size: 60, color: Colors.grey[400]),
                    const SizedBox(height: 10),
                    Text(
                      "${t('loading').replaceAll('...', '')} (Vide)",
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ],
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(10),
                itemCount: jobs.length,
                itemBuilder: (context, index) {
                  final job = jobs[index];
                  final typeColor = _getTypeColor(job['jobType']);
                  bool isTaken = job['status'] == 'TAKEN';
                  bool isCompleted = job['status'] == 'COMPLETED';

                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.only(bottom: 12),
                    color: isCompleted ? Colors.grey[200] : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: InkWell(
                      onTap: () {
                        bool amIArtisan = !widget.isClientMode;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => JobDetailScreen(
                              job: job,
                              currentUserId: widget.userId,
                              isArtisan: amIArtisan,
                            ),
                          ),
                        ).then((_) => _fetchJobs());
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 🖼️ AFFICHAGE IMAGE MINIATURE
                          if (job['photoUrls'] != null &&
                              (job['photoUrls'] as List).isNotEmpty)
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(12),
                              ),
                              child: Image.network(
                                _getImageUrl(
                                  job['photoUrls'][0],
                                ), // ✅ URL propre
                                height: 150,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (c, e, s) => Container(
                                  height: 150,
                                  color: Colors.grey[300],
                                  child: const Icon(Icons.broken_image),
                                ),
                              ),
                            ),

                          Padding(
                            padding: const EdgeInsets.all(15),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: typeColor.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color:
                                              typeColor.withValues(alpha: 0.5),
                                        ),
                                      ),
                                      child: Text(
                                        _getTypeLabel(job['jobType']),
                                        style: TextStyle(
                                          color: typeColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    if (isCompleted)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.grey,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: const Text(
                                          "TERMINÉ",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      )
                                    else if (isTaken)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.green
                                              .withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: const Row(
                                          children: [
                                            Icon(
                                              Icons.check_circle,
                                              size: 14,
                                              color: Colors.green,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              "En cours",
                                              style: TextStyle(
                                                color: Colors.green,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    else
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.location_on,
                                            size: 16,
                                            color: Colors.grey,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            job['city'] ?? "",
                                            style: const TextStyle(
                                              color: Colors.grey,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  job['title'] ?? "",
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  job['description'] ?? "",
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: Colors.grey[700]),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
