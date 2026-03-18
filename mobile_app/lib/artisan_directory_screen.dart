import 'package:flutter/material.dart';

class ArtisanDirectoryScreen extends StatelessWidget {
  const ArtisanDirectoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'Annuaire des Professionnels',
        style: Theme.of(context).textTheme.titleLarge,
      ),
    );
  }
}
