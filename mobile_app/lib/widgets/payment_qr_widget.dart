import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:convert';

class PaymentQrWidget extends StatelessWidget {
  final int jobId;
  final double amount;
  final String artisanName;

  const PaymentQrWidget({
    super.key,
    required this.jobId,
    required this.amount,
    required this.artisanName,
  });

  @override
  Widget build(BuildContext context) {
    // On crée un JSON compact pour le QR Code
    final String qrData = jsonEncode({
      'jId': jobId,
      'amt': amount,
      'date': DateTime.now().toIso8601String(),
      'type': 'CASH_PAYMENT',
    });

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          "Paiement Cash Sécurisé",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const SizedBox(height: 10),
        Text(
          "Montant : $amount DH",
          style: const TextStyle(
            fontSize: 16,
            color: Colors.green,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 20),

        // ✅ GÉNÉRATION DU QR CODE
        QrImageView(
          data: qrData,
          version: QrVersions.auto,
          size: 200.0,
          backgroundColor: Colors.white,
        ),

        const SizedBox(height: 20),
        const Text(
          "Demandez au client de scanner ce code\npour valider la réception du cash.",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }
}
