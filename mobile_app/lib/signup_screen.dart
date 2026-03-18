import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';
import 'translations.dart'; // Contient getCities() et getSpecialties()
import 'client_home_screen.dart';
import 'artisan_home_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  // --- NAVIGATION WIZARD ---
  late PageController _pageController;
  int _currentStep = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentStep);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // États du flux
  bool _showOtpScreen = false;
  bool _isVerified = false;

  // Calcul dynamique des étapes
  int get _totalSteps => _selectedRole == 'ARTISAN' ? 6 : 4;

  // --- CONTRÔLEURS ---
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();

  // --- ÉTATS ---
  String _selectedRole = 'CLIENT';
  String _accountType = 'INDIVIDUAL';

  // Artisan : Listes finales
  final List<String> _selectedCities = [];
  final List<String> _selectedSpecialties = [];

  // Artisan : Variables temporaires pour les Dropdowns
  String? _tempSelectedCity;
  String? _tempSelectedSpecialty;

  // Photo
  File? _profileImage;
  final ImagePicker _picker = ImagePicker();

  // UX
  bool _isLoading = false;
  bool _obscurePassword = true;
  String _errorMessage = '';
  final String baseUrl = Config.baseUrl;

  // Stockage temporaire après OTP
  int? _registeredUserId;
  String? _registeredToken;

  // --- LOGIQUE IMAGE ---
  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (image != null) {
      setState(() {
        _profileImage = File(image.path);
      });
    }
  }

  // --- NAVIGATION ET VALIDATION ---
  void _nextPage() {
    setState(() => _errorMessage = '');
    bool isValid = false;

    // Si on est à l'étape Tel/Pass (Index 3), déclenchement inscription API
    if (_currentStep == 3 && !_isVerified) {
      if (_phoneController.text.trim().isEmpty ||
          _passwordController.text.isEmpty) {
        _setError("Téléphone et mot de passe requis");
        return;
      }
      _registerInitial();
      return;
    }

    switch (_currentStep) {
      case 0: // Rôle
      case 1: // Type
        isValid = true;
        break;
      case 2: // Identité
        if (_nameController.text.trim().isEmpty) {
          _setError("Le nom est obligatoire");
        } else {
          isValid = true;
        }
        break;
      case 3: // Tel/Pass
        isValid = true;
        break;
      case 4: // Artisan : Villes (Multi)
        if (_selectedCities.isEmpty) {
          _setError("Ajoutez au moins une ville avec le bouton +");
        } else {
          isValid = true;
        }
        break;
      case 5: // Artisan : Spécialités (Multi)
        if (_selectedSpecialties.isEmpty) {
          _setError("Ajoutez au moins une spécialité avec le bouton +");
        } else {
          _updateArtisanProfile();
          return;
        }
        break;
    }

    if (isValid) {
      if (_currentStep < _totalSteps - 1) {
        setState(() => _currentStep++);

        if (_pageController.hasClients) {
          _pageController.animateToPage(
            _currentStep,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        }
      }
    }
  }

  void _previousPage() {
    if (_showOtpScreen) {
      setState(() {
        _showOtpScreen = false;
        _errorMessage = '';
      });
      return;
    }

    if (_currentStep > 0) {
      setState(() {
        _errorMessage = '';
        _currentStep--;
      });

      if (_pageController.hasClients) {
        _pageController.animateToPage(
          _currentStep,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    } else {
      Navigator.pop(context);
    }
  }

  void _setError(String msg) {
    setState(() {
      _errorMessage = currentLanguage == 'ar' ? "يرجى التحقق من المدخلات" : msg;
    });
  }

  // --- API 1 : INSCRIPTION INITIALE ---
  Future<void> _registerInitial() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/users/signup'),
      );

      request.fields['fullName'] = _nameController.text.trim();
      request.fields['password'] = _passwordController.text;
      request.fields['role'] = _selectedRole;
      request.fields['accountType'] = _accountType;
      // Identifiant mobile : numéro de téléphone
      final phone = _phoneController.text.trim();
      request.fields['phoneNumber'] = phone;
      request.fields['email'] = phone;

      if (_profileImage != null) {
        request.files.add(
          await http.MultipartFile.fromPath('photo', _profileImage!.path),
        );
      }

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['access_token'] != null) {
          _finalizeLogin(data);
        } else {
          setState(() {
            _showOtpScreen = true;
            _isLoading = false;
          });
        }
      } else if (response.statusCode == 409) {
        setState(() => _errorMessage = "Ce numéro est déjà utilisé");
      } else {
        setState(
          () => _errorMessage = "Erreur serveur: ${response.statusCode}",
        );
      }
    } catch (e) {
      setState(() => _errorMessage = "Erreur connexion: $e");
    } finally {
      if (!_showOtpScreen && mounted) setState(() => _isLoading = false);
    }
  }

  // --- API 2 : VERIFICATION OTP ---
  Future<void> _verifyOtp() async {
    if (_otpController.text.length < 4) {
      setState(() => _errorMessage = "Code invalide");
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/users/verify'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phoneNumber': _phoneController.text.trim(),
          'code': _otpController.text.trim(),
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        await _saveSession(data);

        _registeredUserId = data['user']['id'];
        _registeredToken = data['access_token'];

        if (_selectedRole == 'CLIENT') {
          _goToHome(_selectedRole);
        } else {
          setState(() {
            _isVerified = true;
            _showOtpScreen = false;
            _isLoading = false;
            _currentStep++;
          });

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_pageController.hasClients) {
              _pageController.jumpToPage(_currentStep);
            }
          });
        }
      } else {
        setState(() => _errorMessage = "Code incorrect");
      }
    } catch (e) {
      setState(() => _errorMessage = "Erreur: $e");
    } finally {
      if (mounted && _isLoading) setState(() => _isLoading = false);
    }
  }

  // --- API 3 : MISE A JOUR PROFIL ARTISAN ---
  Future<void> _updateArtisanProfile() async {
    if (_registeredUserId == null || _registeredToken == null) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/users/$_registeredUserId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_registeredToken',
        },
        body: jsonEncode({
          // ✅ CORRECTION ICI : Envoi des listes complètes
          'city': _selectedCities.isNotEmpty ? _selectedCities.first : '',
          'cities': _selectedCities, // Décommenté et activé !
          'specialty': _selectedSpecialties.isNotEmpty
              ? _selectedSpecialties.first
              : '',
          'specialties': _selectedSpecialties,
        }),
      );

      if (response.statusCode == 200) {
        _goToHome('ARTISAN');
      } else {
        setState(() => _errorMessage = "Erreur update: ${response.statusCode}");
      }
    } catch (e) {
      setState(() => _errorMessage = "Erreur réseau: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- HELPERS ---
  Future<void> _saveSession(Map<String, dynamic> data) async {
    final token = data['access_token'];
    final userId = data['user']['id'];
    final role = data['user']['role'];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token);
    await prefs.setInt('userId', userId);
    await prefs.setString('role', role);
  }

  void _finalizeLogin(Map<String, dynamic> data) async {
    await _saveSession(data);
    _goToHome(data['user']['role']);
  }

  void _goToHome(String role) {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (c) => role == 'CLIENT'
            ? ClientHomeScreen(userId: _registeredUserId ?? 0)
            : ArtisanHomeScreen(userId: _registeredUserId ?? 0),
      ),
    );
  }

  // --- BUILDERS & WIDGETS ---

  Widget _buildDropdownWithAdd({
    required String label,
    required String? currentValue,
    required List<String> items,
    required Function(String?) onChanged,
    required VoidCallback onAdd,
    required List<String> selectedItems,
    required Function(String) onRemove,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: currentValue,
                    hint: Text(label),
                    isExpanded: true,
                    items: items.map((String item) {
                      return DropdownMenuItem<String>(
                        value: item,
                        child: Text(item),
                      );
                    }).toList(),
                    onChanged: onChanged,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: currentValue != null ? onAdd : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                shape: const CircleBorder(),
                padding: const EdgeInsets.all(12),
              ),
              child: const Icon(Icons.add, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 15),
        if (selectedItems.isNotEmpty)
          Wrap(
            spacing: 8.0,
            runSpacing: 8.0,
            children: selectedItems.map((item) {
              return Chip(
                label: Text(item),
                backgroundColor: Colors.blueAccent.withValues(alpha: 0.1),
                labelStyle: const TextStyle(color: Colors.blueAccent),
                deleteIcon: const Icon(
                  Icons.close,
                  size: 18,
                  color: Colors.blueAccent,
                ),
                onDeleted: () => onRemove(item),
              );
            }).toList(),
          )
        else
          const Text(
            "Aucun élément ajouté",
            style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  Widget _buildStepTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20.0),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Colors.blueAccent,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildSelectionCard(
    String label,
    IconData icon,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.blueAccent.withValues(alpha: 0.1)
              : Colors.white,
          border: Border.all(
            color: isSelected ? Colors.blueAccent : Colors.grey.shade300,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 30,
              color: isSelected ? Colors.blueAccent : Colors.grey,
            ),
            const SizedBox(width: 20),
            Text(
              label,
              style: TextStyle(
                fontSize: 18,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? Colors.blueAccent : Colors.black87,
              ),
            ),
            const Spacer(),
            if (isSelected)
              const Icon(Icons.check_circle, color: Colors.blueAccent),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isArabic = currentLanguage == 'ar';
    bool isCompany = _accountType == 'COMPANY';

    return Scaffold(
      appBar: AppBar(
        title: Text(t('signup')),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _previousPage,
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: _showOtpScreen
          ? Padding(
              padding: const EdgeInsets.all(30.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.sms_outlined,
                    size: 80,
                    color: Colors.blueAccent,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    isArabic ? "تأكيد رقم الهاتف" : "Vérification OTP",
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Code envoyé au ${_phoneController.text}",
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 30),
                  TextField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 6,
                    style: const TextStyle(
                      fontSize: 24,
                      letterSpacing: 8,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      counterText: "",
                      hintText: "------",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_errorMessage.isNotEmpty)
                    Text(
                      _errorMessage,
                      style: const TextStyle(color: Colors.red),
                    ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _verifyOtp,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text(
                              "Confirmer",
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                LinearProgressIndicator(
                  value: (_currentStep + 1) / _totalSteps,
                  backgroundColor: Colors.grey.shade200,
                  color: Colors.blueAccent,
                  minHeight: 6,
                ),
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      // ETAPE 0 : RÔLE
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            _buildStepTitle(
                              isArabic ? "من أنت؟" : "Qui êtes-vous ?",
                            ),
                            _buildSelectionCard(
                              t('role_client'),
                              Icons.person_outline,
                              _selectedRole == 'CLIENT',
                              () => setState(() => _selectedRole = 'CLIENT'),
                            ),
                            _buildSelectionCard(
                              t('role_artisan'),
                              Icons.handyman_outlined,
                              _selectedRole == 'ARTISAN',
                              () => setState(() => _selectedRole = 'ARTISAN'),
                            ),
                          ],
                        ),
                      ),
                      // ETAPE 1 : TYPE
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            _buildStepTitle(
                              isArabic ? "نوع الحساب" : "Type de compte",
                            ),
                            _buildSelectionCard(
                              t('type_individual'),
                              Icons.person,
                              _accountType == 'INDIVIDUAL',
                              () => setState(() => _accountType = 'INDIVIDUAL'),
                            ),
                            _buildSelectionCard(
                              t('type_company'),
                              Icons.business,
                              _accountType == 'COMPANY',
                              () => setState(() => _accountType = 'COMPANY'),
                            ),
                          ],
                        ),
                      ),
                      // ETAPE 2 : IDENTITE
                      SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            _buildStepTitle(isArabic ? "الهوية" : "Identité"),
                            GestureDetector(
                              onTap: _pickImage,
                              child: CircleAvatar(
                                radius: 50,
                                backgroundColor: Colors.grey.shade200,
                                backgroundImage: _profileImage != null
                                    ? FileImage(_profileImage!)
                                    : null,
                                child: _profileImage == null
                                    ? Icon(
                                        isCompany
                                            ? Icons.business
                                            : Icons.camera_alt,
                                        size: 40,
                                        color: Colors.grey,
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _profileImage == null
                                  ? (isArabic ? "صورة" : "Ajouter photo")
                                  : (isArabic ? "تغيير" : "Modifier"),
                              style: const TextStyle(color: Colors.blueAccent),
                            ),
                            const SizedBox(height: 30),
                            TextField(
                              controller: _nameController,
                              decoration: InputDecoration(
                                labelText: isCompany
                                    ? t('company_name')
                                    : t('full_name'),
                                prefixIcon: Icon(
                                  isCompany ? Icons.business : Icons.person,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // ETAPE 3 : SECURITE
                      SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            _buildStepTitle(
                              isArabic ? "بيانات الدخول" : "Connexion",
                            ),
                            TextField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: t('phone'),
                                prefixIcon: const Icon(Icons.phone_android),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            TextField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText: t('password'),
                                prefixIcon: const Icon(Icons.lock),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility
                                        : Icons.visibility_off,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ETAPE 4 : VILLES
                      if (_selectedRole == 'ARTISAN')
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              _buildStepTitle(
                                isArabic ? "نطاق العمل" : "Vos Villes",
                              ),
                              const Text(
                                "Ajoutez les villes où vous travaillez",
                                style: TextStyle(color: Colors.grey),
                              ),
                              const SizedBox(height: 20),

                              _buildDropdownWithAdd(
                                label: isArabic
                                    ? "اختر المدينة"
                                    : "Choisir une ville",
                                currentValue: _tempSelectedCity,
                                items: getCities()
                                    .where((c) => !_selectedCities.contains(c))
                                    .toList(),
                                onChanged: (val) =>
                                    setState(() => _tempSelectedCity = val),
                                onAdd: () {
                                  if (_tempSelectedCity != null) {
                                    setState(() {
                                      _selectedCities.add(_tempSelectedCity!);
                                      _tempSelectedCity = null;
                                    });
                                  }
                                },
                                selectedItems: _selectedCities,
                                onRemove: (item) => setState(
                                  () => _selectedCities.remove(item),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // ETAPE 5 : SPECIALITES
                      if (_selectedRole == 'ARTISAN')
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              _buildStepTitle(
                                isArabic ? "الخدمات" : "Vos Spécialités",
                              ),
                              const Text(
                                "Ajoutez vos domaines de compétence",
                                style: TextStyle(color: Colors.grey),
                              ),
                              const SizedBox(height: 20),

                              _buildDropdownWithAdd(
                                label: isArabic
                                    ? "اختر التخصص"
                                    : "Choisir une spécialité",
                                currentValue: _tempSelectedSpecialty,
                                items: getSpecialties()
                                    .where(
                                      (s) => !_selectedSpecialties.contains(s),
                                    )
                                    .toList(),
                                onChanged: (val) => setState(
                                  () => _tempSelectedSpecialty = val,
                                ),
                                onAdd: () {
                                  if (_tempSelectedSpecialty != null) {
                                    setState(() {
                                      _selectedSpecialties.add(
                                        _tempSelectedSpecialty!,
                                      );
                                      _tempSelectedSpecialty = null;
                                    });
                                  }
                                },
                                selectedItems: _selectedSpecialties,
                                onRemove: (item) => setState(
                                  () => _selectedSpecialties.remove(item),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (_errorMessage.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    child: Text(
                      _errorMessage,
                      style: const TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _nextPage,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(
                              _currentStep == 3
                                  ? (isArabic
                                        ? "تأكيد واستلام الرمز"
                                        : "Vérifier le numéro (OTP)")
                                  : _currentStep == _totalSteps - 1
                                  ? (isArabic
                                        ? "إنهاء"
                                        : "Terminer l'inscription")
                                  : (isArabic ? "التالي" : "Suivant"),
                              style: const TextStyle(
                                fontSize: 18,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
