import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'welcome_screen.dart'; // ✅ Le nouvel écran de démarrage
import 'client_home_screen.dart';
import 'artisan_home_screen.dart';
import 'translations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Charger les infos
  final prefs = await SharedPreferences.getInstance();

  // 🚨 ASTUCE DE SÉCURITÉ & NETTOYAGE (En cas de compte fantôme) :
  // Décommente la ligne ci-dessous UNE SEULE FOIS, fais un "Hot Restart",
  // puis recommente-la immédiatement. Cela va détruire la session zombie.
  // await prefs.clear();

  final String? token = prefs.getString('token');
  final String? role = prefs.getString('role');
  final int? userId = prefs.getInt('userId');
  final String? savedLang = prefs.getString('language');

  // --- NOUVEAU : TRACE DE DÉBOGAGE POUR LE DÉVELOPPEMENT ---
  debugPrint("=== DÉMARRAGE LAMINE APP ===");
  debugPrint("Utilisateur ID en cache : $userId");
  debugPrint("Rôle en cache : $role");
  debugPrint("Token présent : ${token != null}");
  debugPrint("============================");

  // 2. Appliquer la langue sauvegardée si elle existe
  if (savedLang != null) {
    changeLanguage(savedLang);
  }

  // 3. DÉFINIR L'ÉCRAN DE DÉPART
  // Par défaut : L'écran de choix de langue (WelcomeScreen)
  Widget startScreen = const WelcomeScreen();

  // Si l'utilisateur est déjà connecté, on va direct à l'accueil
  if (token != null && userId != null) {
    if (role == 'CLIENT') {
      startScreen = ClientHomeScreen(userId: userId);
    } else if (role == 'ARTISAN') {
      startScreen = ArtisanHomeScreen(userId: userId);
    }
  }

  runApp(MyApp(startScreen: startScreen));
}

class MyApp extends StatefulWidget {
  final Widget startScreen;
  const MyApp({super.key, required this.startScreen});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final Key _key = UniqueKey();

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: _key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Lameen App',
        theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
        home: widget.startScreen,
      ),
    );
  }
}
