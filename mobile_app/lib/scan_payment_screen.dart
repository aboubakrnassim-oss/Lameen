import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config.dart';

class ScanPaymentScreen extends StatefulWidget {
  const ScanPaymentScreen({super.key});

  @override
  State<ScanPaymentScreen> createState() => _ScanPaymentScreenState();
}

class _ScanPaymentScreenState extends State<ScanPaymentScreen> {
  bool _isProcessing = false;
  // ✅ Contrôleur initialisé proprement
  final MobileScannerController _cameraController = MobileScannerController();

  // ✅ LOGIQUE DE CONFIRMATION DE PAIEMENT
  Future<void> _processPayment(String rawData) async {
    if (_isProcessing) return;

    try {
      final Map<String, dynamic> data = jsonDecode(rawData);

      // Vérification du type de QR Code pour la sécurité
      if (data['type'] != 'CASH_PAYMENT') return;

      setState(() => _isProcessing = true);

      final int jobId = data['jId'];
      final double amount = data['amt'].toDouble();

      // Appel de la route PATCH configurée dans le JobsController
      final response = await http.patch(
        Uri.parse('${Config.baseUrl}/jobs/$jobId/confirm-payment'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'amount': amount}),
      );

      if (response.statusCode == 200) {
        if (mounted) _showSuccessDialog(amount);
      } else {
        throw Exception("Erreur serveur: ${response.statusCode}");
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Erreur de scan : $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showSuccessDialog(double amount) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Icon(Icons.check_circle, color: Colors.green, size: 60),
        content: Text(
          "Paiement de $amount DH validé ! ✅\nLe statut du chantier a été mis à jour.",
          textAlign: TextAlign.center,
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // Ferme le dialogue
              Navigator.pop(context, true); // Retourne à l'écran précédent
            },
            child: const Text("TERMINER"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Scanner le reçu"),
        actions: [
          // ✅ CORRECTION DU FLASH : Utilisation de ValueListenableBuilder sur le contrôleur
          ValueListenableBuilder(
            valueListenable: _cameraController,
            builder: (context, state, child) {
              // On vérifie si le flash est allumé dans l'état actuel du contrôleur
              final isTorchOn = state.torchState == TorchState.on;
              return IconButton(
                icon: Icon(isTorchOn ? Icons.flash_on : Icons.flash_off),
                onPressed: () => _cameraController.toggleTorch(),
              );
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _cameraController,
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null && !_isProcessing) {
                  _processPayment(barcode.rawValue!);
                }
              }
            },
          ),

          // Overlay visuel pour guider l'utilisateur
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),

          if (_isProcessing)
            Container(
              color: Colors.black45,
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _cameraController.dispose();
    super.dispose();
  }
}
