import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'translations.dart';
import 'signup_screen.dart';
import 'client_home_screen.dart';
import 'artisan_home_screen.dart';
import 'config.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final String baseUrl = Config.baseUrl;
  bool _isLoading = false;
  String _errorMessage = '';

  // ✅ CORRECTION : On sauvegarde la langue dans le téléphone
  Future<void> _updateLanguage(String lang) async {
    // 1. Sauvegarde
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', lang);

    // 2. Mise à jour visuelle
    setState(() {
      changeLanguage(lang);
    });
  }

  Future<void> _login() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/users/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phoneNumber': _phoneController.text.trim(),
          'password': _passwordController.text,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final token = data['access_token'];
        final userId = data['user']['id'];
        final role = data['user']['role'];

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', token);
        await prefs.setInt('userId', userId);
        await prefs.setString('role', role);

        if (mounted) {
          if (role == 'CLIENT') {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (c) => ClientHomeScreen(userId: userId),
              ),
            );
          } else if (role == 'ARTISAN') {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (c) => ArtisanHomeScreen(userId: userId),
              ),
            );
          }
        }
      } else {
        setState(
          () => _errorMessage = currentLanguage == 'ar'
              ? "رقم الهاتف أو كلمة المرور غير صحيحة"
              : "Téléphone ou mot de passe incorrect",
        );
      }
    } catch (e) {
      setState(() => _errorMessage = "Erreur: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.handyman, size: 80, color: Colors.blueAccent),
              const SizedBox(height: 20),
              const Text(
                "Lameen App",
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.blueAccent,
                ),
              ),
              const SizedBox(height: 40),

              TextField(
                controller: _phoneController,
                decoration: InputDecoration(
                  labelText: t('phone'),
                  prefixIcon: const Icon(Icons.phone),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                keyboardType: TextInputType.phone,
              ),

              const SizedBox(height: 15),

              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: t('password'),
                  prefixIcon: const Icon(Icons.lock),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),

              const SizedBox(height: 10),
              if (_errorMessage.isNotEmpty)
                Text(_errorMessage, style: const TextStyle(color: Colors.red)),

              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          t('login'),
                          style: const TextStyle(
                            fontSize: 18,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 20),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (c) => const SignupScreen()),
                  );
                },
                child: Text(t('no_account')),
              ),

              const SizedBox(height: 20),

              // Boutons de langue avec indication visuelle (gras/couleur)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => _updateLanguage('fr'),
                    child: Text(
                      "Français",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: currentLanguage == 'fr'
                            ? Colors.blue
                            : Colors.grey,
                      ),
                    ),
                  ),
                  const Text("|"),
                  TextButton(
                    onPressed: () => _updateLanguage('ar'),
                    child: Text(
                      "العربية",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: currentLanguage == 'ar'
                            ? Colors.blue
                            : Colors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
