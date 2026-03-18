import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config.dart';
import 'package:url_launcher/url_launcher.dart';

class AdsBannerWidget extends StatefulWidget {
  final String role; // 'ARTISAN' ou 'CLIENT'
  final String? specialty; // Optionnel : métier de l'artisan

  const AdsBannerWidget({super.key, required this.role, this.specialty});

  @override
  State<AdsBannerWidget> createState() => _AdsBannerWidgetState();
}

class _AdsBannerWidgetState extends State<AdsBannerWidget> {
  List<dynamic> _ads = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchCappedAds();
  }

  Future<void> _fetchCappedAds() async {
    try {
      // On appelle la route filtrée que nous avons créée dans le Controller NestJS
      final uri = Uri.parse('${Config.baseUrl}/ads').replace(
        queryParameters: {
          'role': widget.role,
          if (widget.specialty != null) 'specialty': widget.specialty,
          'type': 'GENERAL',
        },
      );

      final response = await http.get(uri);
      if (response.statusCode == 200) {
        if (mounted) {
          setState(() {
            _ads = jsonDecode(response.body);
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 150,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_ads.isEmpty) {
      return const SizedBox.shrink(); // Ne rien afficher s'il n'y a pas de pub
    }

    return SizedBox(
      height: 180,
      child: PageView.builder(
        itemCount: _ads.length,
        itemBuilder: (context, index) {
          final ad = _ads[index];
          String cleanBaseUrl = Config.baseUrl.split('/api')[0];
          String imageUrl = '$cleanBaseUrl/uploads/ads/${ad['imageUrl']}';

          return GestureDetector(
            onTap: () async {
              if (ad['link'] != null &&
                  await canLaunchUrl(Uri.parse(ad['link']))) {
                await launchUrl(
                  Uri.parse(ad['link']),
                  mode: LaunchMode.externalApplication,
                );
              }
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 5,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  errorBuilder: (c, e, s) => Container(
                    color: Colors.grey[200],
                    child: const Icon(Icons.image_not_supported),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
