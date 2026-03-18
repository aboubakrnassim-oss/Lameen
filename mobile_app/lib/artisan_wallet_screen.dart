import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config.dart';

class ArtisanWalletScreen extends StatefulWidget {
  final int artisanId;

  const ArtisanWalletScreen({super.key, required this.artisanId});

  @override
  State<ArtisanWalletScreen> createState() => _ArtisanWalletScreenState();
}

class _ArtisanWalletScreenState extends State<ArtisanWalletScreen> {
  bool _isLoading = true;
  List<dynamic> _jobs = [];
  double _totalEarned = 0;
  double _totalRemaining = 0;

  @override
  void initState() {
    super.initState();
    _fetchWalletData();
  }

  Future<void> _fetchWalletData() async {
    try {
      // On utilise la route d'historique que nous avons déjà configurée
      final response = await http.get(
        Uri.parse('${Config.baseUrl}/jobs/history/${widget.artisanId}'),
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        double earned = 0;
        double remaining = 0;

        for (var job in data) {
          double total =
              double.tryParse(job['totalPrice']?.toString() ?? '0') ?? 0;
          double paid =
              double.tryParse(job['paidAmount']?.toString() ?? '0') ?? 0;

          earned += paid;
          if (job['status'] != 'COMPLETED') {
            remaining += (total - paid);
          }
        }

        setState(() {
          _jobs = data;
          _totalEarned = earned;
          _totalRemaining = remaining;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur de chargement du portefeuille : $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Mon Portefeuille"),
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildHeaderCards(),
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Détails par Chantier",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _jobs.length,
                    itemBuilder: (context, index) {
                      final job = _jobs[index];
                      return _buildJobFinancialTile(job);
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHeaderCards() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      color: Colors.green[50],
      child: Row(
        children: [
          Expanded(
            child: _statCard("Total Perçu", "$_totalEarned DH", Colors.green),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _statCard(
              "Reste à percevoir",
              "$_totalRemaining DH",
              Colors.orange,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
      ),
      child: Column(
        children: [
          Text(title, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJobFinancialTile(dynamic job) {
    double total = double.tryParse(job['totalPrice']?.toString() ?? '0') ?? 0;
    double paid = double.tryParse(job['paidAmount']?.toString() ?? '0') ?? 0;
    double progress = total > 0 ? (paid / total) : 0;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListTile(
        title: Text(
          job['title'],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.grey[200],
              color: Colors.green,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Payé: $paid DH", style: const TextStyle(fontSize: 12)),
                Text(
                  "Total: $total DH",
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
