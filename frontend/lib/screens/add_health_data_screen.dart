import 'package:flutter/material.dart';
import 'services/prediction_service.dart';
import 'ai_prediction_result_screen.dart';

class AddHealthDataScreen extends StatefulWidget {
  const AddHealthDataScreen({super.key});

  @override
  State<AddHealthDataScreen> createState() => _AddHealthDataScreenState();
}

class _AddHealthDataScreenState extends State<AddHealthDataScreen> {
  final _formKey = GlobalKey<FormState>();
  final PredictionService _predictionService = PredictionService();
  bool _isLoading = false;

  // Toggle Tab
  int _selectedTab = 0; // 0: Manual Input, 1: Sensor Stream

  // Controllers for Numeric Inputs
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _apHiController = TextEditingController();
  final TextEditingController _apLoController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  // Categorical Parameters (Mapped to ML Dataset Values)
  int _gender = 2; // 1: Female, 2: Male
  int _cholesterol = 1; // 1: Normal, 2: Above Normal, 3: Well Above Normal
  int _glucose = 1; // 1: Normal, 2: Above Normal, 3: Well Above Normal
  int _smoke = 0; // 0: No, 1: Yes
  int _alco = 0; // 0: No, 1: Yes
  int _active = 1; // 0: No, 1: Yes

  @override
  void dispose() {
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _apHiController.dispose();
    _apLoController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _saveData() async {
    if (_formKey.currentState?.validate() ?? false) {
      // NOTE: 'notes' is intentionally excluded here -- the backend's
      // PatientRecord schema doesn't have a notes field. If you want to
      // store notes, save them separately to Firestore (health_data
      // collection), not through the /predict call.
      final Map<String, dynamic> healthData = {
        'age_years': double.tryParse(_ageController.text.trim()) ?? 0,
        'gender': _gender,
        'height_cm': double.tryParse(_heightController.text.trim()) ?? 0,
        'weight_kg': double.tryParse(_weightController.text.trim()) ?? 0,
        'ap_hi': double.tryParse(_apHiController.text.trim()) ?? 0,
        'ap_lo': double.tryParse(_apLoController.text.trim()) ?? 0,
        'cholesterol': _cholesterol,
        'gluc': _glucose,
        'smoke': _smoke,
        'alco': _alco,
        'active': _active,
      };

      setState(() => _isLoading = true);

      try {
        final result = await _predictionService.predictRisk(healthData);

        if (!mounted) return;
        setState(() => _isLoading = false);

        // 👉 PUT IT HERE (Replaces previous Navigator block)
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => AiPredictionResultScreen(
              confidenceScore: (result['cvd_probability'] as num).toDouble(),
              riskTier: result['risk_band'] as String,
              modelUsed: result['model_used'] as String?,
              inputs: healthData, // <--- Passes the exact form data entered
            ),
          ),
        );
      } catch (e) {
        if (!mounted) return;
        setState(() => _isLoading = false);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade600,
            content: Text(e.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryBlue = Color(0xFF0082FB);
    const Color surfaceBg = Color(0xFFF8FAFC);
    const Color primaryNavy = Color(0xFF0F172A);

    return Scaffold(
      backgroundColor: surfaceBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          physics: const BouncingScrollPhysics(),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Top App Bar
                Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: primaryNavy),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    const Expanded(
                      child: Center(
                        child: Text(
                          'Add Health Data',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: primaryNavy,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 48), // Balance spacing
                  ],
                ),

                const SizedBox(height: 20),

                // 2. Tab Switcher
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0).withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedTab = 0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: _selectedTab == 0 ? primaryBlue : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'Manual Input',
                              style: TextStyle(
                                color: _selectedTab == 0 ? Colors.white : Colors.blueGrey.shade700,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedTab = 1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: _selectedTab == 1 ? primaryBlue : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'Sensor Stream',
                              style: TextStyle(
                                color: _selectedTab == 1 ? Colors.white : Colors.blueGrey.shade700,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // 3. Form Input Cards

                // Age Card (1 to 120)
                _buildNumericCard(
                  icon: Icons.cake_rounded,
                  iconColor: const Color(0xFFEF4444),
                  iconBg: const Color(0xFFFEE2E2),
                  label: 'Age',
                  unit: 'years',
                  controller: _ageController,
                  hint: '50',
                  min: 1,
                  max: 120,
                ),

                // Gender Card (1: Female, 2: Male)
                _buildDropdownCard<int>(
                  icon: Icons.wc_rounded,
                  iconColor: const Color(0xFF8B5CF6),
                  iconBg: const Color(0xFFEDE9FE),
                  label: 'Gender',
                  unit: 'biological',
                  value: _gender,
                  items: const [
                    DropdownMenuItem(value: 2, child: Text('Male')),
                    DropdownMenuItem(value: 1, child: Text('Female')),
                  ],
                  onChanged: (val) => setState(() => _gender = val ?? 2),
                ),

                // Height Card (100 to 250 cm)
                _buildNumericCard(
                  icon: Icons.height_rounded,
                  iconColor: const Color(0xFF0EA5E9),
                  iconBg: const Color(0xFFE0F2FE),
                  label: 'Height',
                  unit: 'cm',
                  controller: _heightController,
                  hint: '165',
                  min: 100,
                  max: 250,
                ),

                // Weight Card (20 to 300 kg)
                _buildNumericCard(
                  icon: Icons.monitor_weight_outlined,
                  iconColor: const Color(0xFF6366F1),
                  iconBg: const Color(0xFFEEF2FF),
                  label: 'Weight',
                  unit: 'kg',
                  controller: _weightController,
                  hint: '70',
                  min: 20,
                  max: 300,
                ),

                // Systolic BP Card (ap_hi: 60 to 250 mmHg)
                _buildNumericCard(
                  icon: Icons.water_drop_rounded,
                  iconColor: const Color(0xFF10B981),
                  iconBg: const Color(0xFFD1FAE5),
                  label: 'Systolic Blood Pressure (ap_hi)',
                  unit: 'mmHg',
                  controller: _apHiController,
                  hint: '120',
                  min: 60,
                  max: 250,
                ),

                // Diastolic BP Card (ap_lo: 30 to 200 mmHg)
                _buildNumericCard(
                  icon: Icons.opacity_rounded,
                  iconColor: const Color(0xFF14B8A6),
                  iconBg: const Color(0xFFCCFBF1),
                  label: 'Diastolic Blood Pressure (ap_lo)',
                  unit: 'mmHg',
                  controller: _apLoController,
                  hint: '80',
                  min: 30,
                  max: 200,
                ),

                // Cholesterol Level Card (1: Normal, 2: Above Normal, 3: Well Above Normal)
                _buildDropdownCard<int>(
                  icon: Icons.bubble_chart_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  iconBg: const Color(0xFFFEF3C7),
                  label: 'Cholesterol Level',
                  unit: 'test category',
                  value: _cholesterol,
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('Normal (1)')),
                    DropdownMenuItem(value: 2, child: Text('Above Normal (2)')),
                    DropdownMenuItem(value: 3, child: Text('Well Above Normal (3)')),
                  ],
                  onChanged: (val) => setState(() => _cholesterol = val ?? 1),
                ),

                // Glucose Level Card (1: Normal, 2: Above Normal, 3: Well Above Normal)
                _buildDropdownCard<int>(
                  icon: Icons.bloodtype_rounded,
                  iconColor: const Color(0xFFF97316),
                  iconBg: const Color(0xFFFFEDD5),
                  label: 'Glucose Level',
                  unit: 'fasting/random',
                  value: _glucose,
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('Normal (1)')),
                    DropdownMenuItem(value: 2, child: Text('Above Normal (2)')),
                    DropdownMenuItem(value: 3, child: Text('Well Above Normal (3)')),
                  ],
                  onChanged: (val) => setState(() => _glucose = val ?? 1),
                ),

                // Smoking Status (0: No, 1: Yes)
                _buildDropdownCard<int>(
                  icon: Icons.smoking_rooms_rounded,
                  iconColor: const Color(0xFF64748B),
                  iconBg: const Color(0xFFF1F5F9),
                  label: 'Smoking Habit',
                  unit: 'lifestyle',
                  value: _smoke,
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Non-Smoker (No)')),
                    DropdownMenuItem(value: 1, child: Text('Smoker (Yes)')),
                  ],
                  onChanged: (val) => setState(() => _smoke = val ?? 0),
                ),

                // Alcohol Intake (0: No, 1: Yes)
                _buildDropdownCard<int>(
                  icon: Icons.local_bar_rounded,
                  iconColor: const Color(0xFFEC4899),
                  iconBg: const Color(0xFFFCE7F3),
                  label: 'Alcohol Intake',
                  unit: 'lifestyle',
                  value: _alco,
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('No')),
                    DropdownMenuItem(value: 1, child: Text('Yes')),
                  ],
                  onChanged: (val) => setState(() => _alco = val ?? 0),
                ),

                // Physical Activity (0: No, 1: Yes)
                _buildDropdownCard<int>(
                  icon: Icons.fitness_center_rounded,
                  iconColor: const Color(0xFF059669),
                  iconBg: const Color(0xFFD1FAE5),
                  label: 'Physical Activity / Exercise',
                  unit: 'active daily',
                  value: _active,
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('Active (Yes)')),
                    DropdownMenuItem(value: 0, child: Text('Sedentary (No)')),
                  ],
                  onChanged: (val) => setState(() => _active = val ?? 1),
                ),

                // Notes Card
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.grey.shade200),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RichText(
                        text: const TextSpan(
                          text: 'Notes ',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                          children: [
                            TextSpan(
                              text: '(Optional)',
                              style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8), fontWeight: FontWeight.w400),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: 'How are you feeling today? (e.g. Mild headache after meal)',
                          hintStyle: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 4. Primary Button: Save Data
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveData,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryBlue,
                      disabledBackgroundColor: primaryBlue.withValues(alpha: 0.6),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Save Data',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),

                const SizedBox(height: 12),

                // 5. Secondary Button: Connect IoT Sensor
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      // Navigate to IoT Stream/Sensor connection screen
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: primaryBlue, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.link_rounded, color: primaryBlue, size: 20),
                    label: const Text(
                      'Connect IoT Sensor',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: primaryBlue,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Helper Widget: Numeric Input Card
  Widget _buildNumericCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String label,
    required String unit,
    required TextEditingController controller,
    required String hint,
    required double min,
    required double max,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                Text(
                  '($unit)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 75,
            child: TextFormField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade300,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) return 'Req';
                final numVal = double.tryParse(val.trim());
                if (numVal == null || numVal < min || numVal > max) {
                  return '$min-$max';
                }
                return null;
              },
            ),
          ),
        ],
      ),
    );
  }

  // Helper Widget: Dropdown / Option Selector Card
  Widget _buildDropdownCard<T>({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String label,
    required String unit,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                Text(
                  '($unit)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              items: items,
              onChanged: onChanged,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF0F172A)),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}