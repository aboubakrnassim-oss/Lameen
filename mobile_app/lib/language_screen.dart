import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'translations.dart';
import 'login_screen.dart'; // ✅ Import nécessaire pour la redirection

class LanguageScreen extends StatefulWidget {
  final bool isFirstStart; // ✅ Nouveau paramètre

  // Par défaut isFirstStart est false (cas du profil)
  const LanguageScreen({super.key, this.isFirstStart = false});

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  bool _isLoading = false;

  Future<void> _changeLanguage(String languageCode) async {
    setState(() => _isLoading = true);

    // 1. Sauvegarde
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', languageCode);

    // 2. Mise à jour globale
    changeLanguage(languageCode);

    // 3. Délai visuel
    await Future.delayed(const Duration(milliseconds: 200));

    if (mounted) {
      setState(() => _isLoading = false);

      // ✅ LOGIQUE DE NAVIGATION ADAPTATIVE
      if (widget.isFirstStart) {
        // Cas 1 : Premier lancement -> On va vers Login (sans retour possible)
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      } else {
        // Cas 2 : Depuis le Profil -> On revient en arrière
        Navigator.pop(context, true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('change_language')),
        backgroundColor: Colors.blueAccent,
        foregroundColor: Colors.white,
        // Si c'est le premier démarrage, on cache la flèche retour
        automaticallyImplyLeading: !widget.isFirstStart,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                const SizedBox(height: 20),
                // Petit message d'accueil si c'est le premier lancement
                if (widget.isFirstStart)
                  const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text(
                      "Marhba ! Choisissez votre langue\nمرحبا ! اختر لغتك",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                  ),

                _buildLanguageItem(
                  "Français",
                  "Langue par défaut",
                  "fr",
                  "🇫🇷",
                ),
                const Divider(),
                _buildLanguageItem("العربية", "النسخة العربية", "ar", "🇲🇦"),
              ],
            ),
    );
  }

  Widget _buildLanguageItem(
    String title,
    String subtitle,
    String code,
    String flag,
  ) {
    bool isSelected = currentLanguage == code;
    return ListTile(
      leading: Text(flag, style: const TextStyle(fontSize: 30)),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? Colors.blueAccent : Colors.black,
        ),
      ),
      subtitle: Text(subtitle),
      trailing: isSelected
          ? const Icon(Icons.check_circle, color: Colors.blueAccent)
          : const Icon(Icons.circle_outlined, color: Colors.grey),
      onTap: () => _changeLanguage(code),
    );
  }
}
