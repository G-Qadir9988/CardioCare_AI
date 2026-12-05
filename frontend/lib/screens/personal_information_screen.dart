import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'widgets/bottom_fade_scroll.dart';

class PersonalInformationScreen extends StatefulWidget {
  const PersonalInformationScreen({super.key});

  @override
  State<PersonalInformationScreen> createState() => _PersonalInformationScreenState();
}

class _PersonalInformationScreenState extends State<PersonalInformationScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final FocusNode _cityFocusNode = FocusNode();

  // Parsed date of birth. Kept alongside the text controller so we can
  // compute `age` (used by the prediction model) when saving.
  DateTime? _dob;

  String _selectedGender = 'Male';
  String _selectedCountry = 'Pakistan';

  bool _isLoading = true;
  bool _isSaving = false;

  final List<String> _genderOptions = ['Male', 'Female', 'Other'];
  final List<String> _countryOptions = [
    'Pakistan',
    'United States',
    'United Kingdom',
    'Saudi Arabia',
    'UAE',
    'Canada',
    'Australia',
    'Germany'
  ];

  // Comprehensive list of cities
  final List<String> _popularCities = [
    'Islamabad',
    'Rawalpindi',
    'Lahore',
    'Karachi',
    'Peshawar',
    'Faisalabad',
    'Multan',
    'Quetta',
    'Gujranwala',
    'Sialkot',
    'Hyderabad',
    'Bahawalpur',
    'Sargodha',
    'Abbottabad',
    'Mardan',
    'Sukkur',
    'Gujrat',
    'Wah Cantt',
    'Taxila',
    'Jhelum',
    'Mirpur',
    'Muzaffarabad',
    'Gilgit',
    'Skardu',
    'Sahiwal',
    'Rahim Yar Khan',
    'Dera Ghazi Khan',
    'Sheikhupura',
    'Kasur',
    'Larkana',
    'Nawabshah',
    'Mingora',
    'Swat',
    'Kohat',
    'Bannu',
    'Dera Ismail Khan',
    'Chiniot',
    'Kamoke',
    'Hafizabad',
    'Attock'
  ];

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _dobController.dispose();
    _cityController.dispose();
    _cityFocusNode.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------
  // Date helpers
  // ---------------------------------------------------------------------

  DateTime? _parseDob(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    final parts = s.split('/').map((e) => e.trim()).toList();
    if (parts.length != 3) return null;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null) return null;
    return DateTime(y, m, d);
  }

  String _formatDob(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$day / $month / ${d.year}';
  }

  int _ageFrom(DateTime dob) {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age;
  }

  // ---------------------------------------------------------------------
  // Load existing data from FirebaseAuth & Firestore
  // ---------------------------------------------------------------------
  Future<void> _loadUserData() async {
    final User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    _emailController.text = currentUser.email ?? '';

    try {
      final DocumentSnapshot doc =
          await _firestore.collection('users').doc(currentUser.uid).get();
      final data = doc.data() as Map<String, dynamic>?;

      if (data != null) {
        // 'fullName' is the single source of truth (same field the signup
        // screen, Home and Profile read). 'name' is only a fallback for
        // accounts saved by the older version of this screen.
        final String savedName = (data['fullName'] ?? data['name'] ?? '').toString();
        if (savedName.isNotEmpty) {
          _fullNameController.text = savedName;
        }

        if ((data['email'] ?? '').toString().isNotEmpty) {
          _emailController.text = data['email'].toString();
        }

        final DateTime? parsedDob = _parseDob(data['dob']?.toString());
        if (parsedDob != null) {
          _dob = parsedDob;
          _dobController.text = _formatDob(parsedDob);
        }

        if (_genderOptions.contains(data['gender'])) {
          _selectedGender = data['gender'];
        }
        if (_countryOptions.contains(data['country'])) {
          _selectedCountry = data['country'];
        }
        if ((data['city'] ?? '').toString().isNotEmpty) {
          _cityController.text = data['city'].toString();
        }
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Date of Birth Picker
  Future<void> _pickDateOfBirth() async {
    final DateTime initialDate = _dob ?? DateTime(2000, 5, 12);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF00A3B5),
              onPrimary: Colors.white,
              onSurface: Color(0xFF1E293B),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _dob = picked;
        _dobController.text = _formatDob(picked);
      });
    }
  }

  // ---------------------------------------------------------------------
  // Save / Update to Cloud Firestore
  // ---------------------------------------------------------------------
  Future<void> _saveUserData() async {
    final User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      _showSnackbar('User not authenticated. Please log in again.', isError: true);
      return;
    }

    // Same rule as the signup screen: letters and spaces only, min 3 chars.
    final String name = _fullNameController.text.trim();
    if (name.length < 3 || !RegExp(r'^[A-Za-z ]+$').hasMatch(name)) {
      _showSnackbar('Please enter a valid full name (letters only, min 3 characters).',
          isError: true);
      return;
    }

    // Age feeds the ML model, so keep it sensible and in sync with the DOB.
    int? age;
    if (_dob != null) {
      age = _ageFrom(_dob!);
      if (age < 1 || age > 120) {
        _showSnackbar('Please choose a valid date of birth.', isError: true);
        return;
      }
    }

    setState(() => _isSaving = true);

    try {
      final String city = _cityController.text.trim();

      final Map<String, dynamic> updateData = {
        'fullName': name,
        'email': _emailController.text.trim(),
        if (_dobController.text.trim().isNotEmpty) 'dob': _dobController.text.trim(),
        if (age != null) 'age': age,
        'gender': _selectedGender,
        'country': _selectedCountry,
        if (city.isNotEmpty) 'city': city,
        // Remove the old duplicate field written by the previous version of
        // this screen, so only 'fullName' exists from now on.
        'name': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await _firestore.collection('users').doc(currentUser.uid).set(
            updateData,
            SetOptions(merge: true),
          );

      await currentUser.updateDisplayName(name);

      if (mounted) {
        _showSnackbar('Personal details updated successfully!', isError: false);
      }
    } catch (e) {
      if (mounted) {
        _showSnackbar('Failed to save changes: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showSnackbar(String msg, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError ? const Color(0xFFEF4444) : const Color(0xFF00A3B5),
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color tealHeaderBg = Color(0xFF0A2E36);
    const Color primaryTeal = Color(0xFF00A3B5);
    const Color screenBg = Color(0xFFF6F9FA);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: primaryTeal))
            : Column(
                children: [
                  // 1. Top Header Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
                          onPressed: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 34,
                          height: 34,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: primaryTeal.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: Image.asset(
                            'assets/images/personal_info_icon.png',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(Icons.favorite_rounded, color: primaryTeal, size: 22),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Personal Information',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Manage your basic personal details.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF2FD1E5),
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.verified_user_outlined, color: primaryTeal, size: 24),
                        const SizedBox(width: 6),
                      ],
                    ),
                  ),

                  // 2. Main Body Container
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: screenBg,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(28),
                          topRight: Radius.circular(28),
                        ),
                      ),
                      child: BottomFadeScroll(
                        fadeColor: screenBg,
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Info Card
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: Colors.grey.shade200),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE0F7FA),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(Icons.person_outline_rounded,
                                          color: primaryTeal, size: 24),
                                    ),
                                    const SizedBox(width: 14),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Your Information',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF0F172A),
                                            ),
                                          ),
                                          SizedBox(height: 3),
                                          Text(
                                            'Keep your information up to date to help us personalize your health experience.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF64748B),
                                              height: 1.3,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 22),

                              // Basic Information Header
                              const Row(
                                children: [
                                  Icon(Icons.person_outline_rounded, color: primaryTeal, size: 20),
                                  SizedBox(width: 8),
                                  Text(
                                    'Basic Information',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 20, thickness: 0.8, color: Color(0xFFE2E8F0)),
                              const SizedBox(height: 4),

                              // Full Name
                              _buildLabel('Full Name'),
                              _buildInputField(
                                controller: _fullNameController,
                                icon: Icons.person_outline_rounded,
                                hint: 'Enter your full name',
                              ),

                              const SizedBox(height: 14),

                              // Email Address (Read-only)
                              _buildLabel('Email Address'),
                              _buildInputField(
                                controller: _emailController,
                                icon: Icons.mail_outline_rounded,
                                hint: 'user@example.com',
                                readOnly: true,
                              ),

                              const SizedBox(height: 14),

                              // DOB & Gender
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _buildLabel('Date of Birth'),
                                        GestureDetector(
                                          onTap: _pickDateOfBirth,
                                          child: Container(
                                            height: 50,
                                            padding: const EdgeInsets.symmetric(horizontal: 12),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(color: Colors.grey.shade300),
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(Icons.calendar_today_outlined,
                                                    color: primaryTeal, size: 18),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    _dobController.text.isEmpty
                                                        ? 'Select date'
                                                        : _dobController.text,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w600,
                                                      color: _dobController.text.isEmpty
                                                          ? Colors.grey.shade400
                                                          : const Color(0xFF1E293B),
                                                    ),
                                                  ),
                                                ),
                                                Icon(Icons.calendar_month_outlined,
                                                    size: 18, color: Colors.grey.shade400),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _buildLabel('Gender'),
                                        Container(
                                          height: 50,
                                          padding: const EdgeInsets.symmetric(horizontal: 12),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: Colors.grey.shade300),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(Icons.person_outline_rounded,
                                                  color: primaryTeal, size: 18),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: DropdownButtonHideUnderline(
                                                  child: DropdownButton<String>(
                                                    value: _selectedGender,
                                                    isExpanded: true,
                                                    icon: Icon(Icons.keyboard_arrow_down_rounded,
                                                        color: Colors.grey.shade500),
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w600,
                                                      color: Color(0xFF1E293B),
                                                    ),
                                                    onChanged: (val) {
                                                      if (val != null) {
                                                        setState(() => _selectedGender = val);
                                                      }
                                                    },
                                                    items: _genderOptions.map((g) {
                                                      return DropdownMenuItem(value: g, child: Text(g));
                                                    }).toList(),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 24),

                              // Location Section Header
                              const Row(
                                children: [
                                  Icon(Icons.location_on_outlined, color: primaryTeal, size: 20),
                                  SizedBox(width: 8),
                                  Text(
                                    'Location',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 20, thickness: 0.8, color: Color(0xFFE2E8F0)),
                              const SizedBox(height: 4),

                              // Country Dropdown
                              _buildLabel('Country'),
                              Container(
                                height: 50,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.language_rounded, color: primaryTeal, size: 20),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String>(
                                          value: _selectedCountry,
                                          isExpanded: true,
                                          icon: Icon(Icons.keyboard_arrow_down_rounded,
                                              color: Colors.grey.shade500),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF1E293B),
                                          ),
                                          onChanged: (val) {
                                            if (val != null) {
                                              setState(() => _selectedCountry = val);
                                            }
                                          },
                                          items: _countryOptions.map((c) {
                                            return DropdownMenuItem(value: c, child: Text(c));
                                          }).toList(),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 14),

                              // City Autocomplete + Free Custom Typing
                              _buildLabel('City'),
                              RawAutocomplete<String>(
                                textEditingController: _cityController,
                                focusNode: _cityFocusNode,
                                optionsBuilder: (TextEditingValue textEditingValue) {
                                  if (textEditingValue.text.isEmpty) {
                                    return _popularCities.take(6);
                                  }
                                  return _popularCities.where((String city) {
                                    return city
                                        .toLowerCase()
                                        .contains(textEditingValue.text.toLowerCase());
                                  });
                                },
                                fieldViewBuilder: (BuildContext context,
                                    TextEditingController fieldTextEditingController,
                                    FocusNode fieldFocusNode,
                                    VoidCallback onFieldSubmitted) {
                                  return Container(
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.grey.shade300),
                                    ),
                                    child: TextField(
                                      controller: fieldTextEditingController,
                                      focusNode: fieldFocusNode,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1E293B),
                                      ),
                                      decoration: InputDecoration(
                                        prefixIcon: const Icon(Icons.location_city_rounded,
                                            color: primaryTeal, size: 20),
                                        hintText: 'Type or choose your city...',
                                        hintStyle:
                                            TextStyle(color: Colors.grey.shade400, fontSize: 13),
                                        suffixIcon:
                                            Icon(Icons.arrow_drop_down, color: Colors.grey.shade500),
                                        border: InputBorder.none,
                                        contentPadding: const EdgeInsets.symmetric(
                                            vertical: 14, horizontal: 10),
                                      ),
                                    ),
                                  );
                                },
                                optionsViewBuilder: (BuildContext context,
                                    AutocompleteOnSelected<String> onSelected,
                                    Iterable<String> options) {
                                  return Align(
                                    alignment: Alignment.topLeft,
                                    child: Material(
                                      elevation: 6.0,
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        width: MediaQuery.of(context).size.width - 40,
                                        constraints: const BoxConstraints(maxHeight: 200),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: Colors.grey.shade200),
                                        ),
                                        child: ListView.separated(
                                          padding: EdgeInsets.zero,
                                          shrinkWrap: true,
                                          itemCount: options.length,
                                          separatorBuilder: (context, index) =>
                                              const Divider(height: 1, color: Color(0xFFF1F5F9)),
                                          itemBuilder: (BuildContext context, int index) {
                                            final String option = options.elementAt(index);
                                            return InkWell(
                                              onTap: () => onSelected(option),
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(
                                                    horizontal: 16.0, vertical: 12.0),
                                                child: Row(
                                                  children: [
                                                    const Icon(Icons.location_on_outlined,
                                                        size: 16, color: primaryTeal),
                                                    const SizedBox(width: 10),
                                                    Text(
                                                      option,
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight: FontWeight.w600,
                                                        color: Color(0xFF1E293B),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),

                              const SizedBox(height: 28),

                              // Save Changes Button
                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: ElevatedButton.icon(
                                  onPressed: _isSaving ? null : _saveUserData,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryTeal,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: _isSaving
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                              color: Colors.white, strokeWidth: 2),
                                        )
                                      : const Icon(Icons.check_circle_outline_rounded,
                                          color: Colors.white, size: 20),
                                  label: Text(
                                    _isSaving ? 'Saving...' : 'Save Changes',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Color(0xFF1E293B),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    bool readOnly = false,
  }) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: readOnly ? const Color(0xFFF1F5F9) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: TextField(
        controller: controller,
        readOnly: readOnly,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: readOnly ? Colors.blueGrey.shade700 : const Color(0xFF1E293B),
        ),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: const Color(0xFF00A3B5), size: 20),
          hintText: hint,
          hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        ),
      ),
    );
  }
}