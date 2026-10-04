import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'services/prediction_service.dart';
import 'ai_prediction_result_screen.dart';
import 'widgets/bottom_fade_scroll.dart';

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
  final TextEditingController _heightFeetController = TextEditingController();
  final TextEditingController _heightInchesController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _heartRateController = TextEditingController();
  final TextEditingController _apHiController = TextEditingController();
  final TextEditingController _apLoController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  // Scroll indicator for the form.
  final ScrollController _scrollController = ScrollController();

  // One FocusNode per numeric field so tapping ANYWHERE on a card (not just
  // the tiny number itself) focuses that field's keyboard input.
  final FocusNode _ageFocus = FocusNode();
  final FocusNode _heightFocus = FocusNode();
  final FocusNode _weightFocus = FocusNode();
  final FocusNode _heartRateFocus = FocusNode();
  final FocusNode _apHiFocus = FocusNode();
  final FocusNode _apLoFocus = FocusNode();

  // Height can be entered in cm or ft/in -- always converted to cm before
  // it's sent to the backend, since the ML model expects height_cm.
  String _heightUnit = 'cm'; // 'cm' | 'ft'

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
    _heightFeetController.dispose();
    _heightInchesController.dispose();
    _weightController.dispose();
    _heartRateController.dispose();
    _apHiController.dispose();
    _apLoController.dispose();
    _notesController.dispose();
    _scrollController.dispose();
    _ageFocus.dispose();
    _heightFocus.dispose();
    _weightFocus.dispose();
    _heartRateFocus.dispose();
    _apHiFocus.dispose();
    _apLoFocus.dispose();
    super.dispose();
  }

  /// Converts whatever unit the user picked into height_cm (what the
  /// backend/ML model expects). Returns null if the entered value can't be
  /// parsed, so _saveData can show a clear validation error.
  double? _resolveHeightCm() {
    if (_heightUnit == 'ft') {
      final feet = double.tryParse(_heightFeetController.text.trim());
      final inches = double.tryParse(_heightInchesController.text.trim());
      if (feet == null) return null;
      final totalInches = (feet * 12) + (inches ?? 0);
      return double.parse((totalInches * 2.54).toStringAsFixed(1));
    }
    return double.tryParse(_heightController.text.trim());
  }

  /// Heart rate is collected here for the app's own vitals tracking (the
  /// Home screen's "Heart Rate" average), but it is NOT part of the
  /// cardiovascular risk dataset/model -- the trained model was never
  /// given a heart_rate feature, so sending it to /predict would either be
  /// silently ignored or rejected by the backend schema. Keeping it in a
  /// separate Firestore subcollection (instead of the `healthData` payload
  /// below) means the risk score stays accurate to what the model actually
  /// uses, while this reading still gets tracked and averaged for the
  /// dashboard.
  ///
  /// Stored in Firestore under the user's own account (not local device
  /// storage) so it's tied to the account itself -- it survives server
  /// restarts, app reinstalls, and shows up correctly even if the same
  /// device is later used to log into a different account.
  Future<void> _logHeartRate(int bpm) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return; // not signed in -- nothing to attach this reading to

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('heart_rate_log')
        .add({
      'value': bpm,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _saveData() async {
    if (_formKey.currentState?.validate() ?? false) {
      final heightCm = _resolveHeightCm();
      if (heightCm == null || heightCm < 100 || heightCm > 250) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade600,
            content: Text(
              _heightUnit == 'ft'
                  ? "Height must be between 3'3\" and 8'2\" (100-250 cm)."
                  : "Height must be between 100-250 cm.",
            ),
          ),
        );
        return;
      }

      // NOTE: 'notes' is intentionally excluded here -- the backend's
      // PatientRecord schema doesn't have a notes field. If you want to
      // store notes, save them separately to Firestore (health_data
      // collection), not through the /predict call.
      final Map<String, dynamic> healthData = {
        'age_years': double.tryParse(_ageController.text.trim()) ?? 0,
        'gender': _gender,
        'height_cm': heightCm,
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

      // Logged separately from `healthData` on purpose -- see
      // _logHeartRate's doc comment above.
      final heartRateBpm = int.tryParse(_heartRateController.text.trim());
      if (heartRateBpm != null) {
        await _logHeartRate(heartRateBpm);
      }

      try {
        final result = await _predictionService.predictRisk(healthData);

        if (!mounted) return;
        setState(() => _isLoading = false);

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => AiPredictionResultScreen(
              confidenceScore: (result['cvd_probability'] as num).toDouble(),
              riskTier: result['risk_band'] as String,
              modelUsed: result['model_used'] as String?,
              inputs: healthData,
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
    } else {
      // Required field left empty, or a value outside the allowed range --
      // each invalid card already shows its own red hint, this just makes
      // sure the user notices something needs fixing.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade600,
          content: const Text('Please fix the highlighted fields before continuing.'),
        ),
      );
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
        child: BottomFadeScroll(
          fadeColor: surfaceBg,
          child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          physics: const BouncingScrollPhysics(),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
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
                    Expanded(
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: Image.asset(
                                'assets/images/add_health_data_title_icon.png',
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) {
                                  // Falls back to a Material icon if the flat
                                  // icon file hasn't been added/renamed yet.
                                  return const Icon(Icons.favorite_rounded, color: primaryNavy, size: 22);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Add Health Data',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: primaryNavy,
                              ),
                            ),
                          ],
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
                  iconAsset: 'assets/images/age_icon.png',
                  label: 'Age',
                  unit: 'years',
                  controller: _ageController,
                  focusNode: _ageFocus,
                  hint: '50',
                  min: 1,
                  max: 120,
                ),

                // Gender Card (1: Female, 2: Male)
                _buildDropdownCard<int>(
                  icon: Icons.wc_rounded,
                  iconColor: const Color(0xFF8B5CF6),
                  iconBg: const Color(0xFFEDE9FE),
                  iconAsset: 'assets/images/gender_icon.png',
                  label: 'Gender',
                  unit: 'biological',
                  value: _gender,
                  items: const [
                    DropdownMenuItem(value: 2, child: Text('Male')),
                    DropdownMenuItem(value: 1, child: Text('Female')),
                  ],
                  onChanged: (val) => setState(() => _gender = val ?? 2),
                ),

                // Height Card (100 to 250 cm, or enter in ft/in)
                _buildHeightCard(),

                // Weight Card (20 to 300 kg)
                _buildNumericCard(
                  icon: Icons.monitor_weight_outlined,
                  iconColor: const Color(0xFF6366F1),
                  iconBg: const Color(0xFFEEF2FF),
                  iconAsset: 'assets/images/weight_icon.png',
                  label: 'Weight',
                  unit: 'kg',
                  controller: _weightController,
                  focusNode: _weightFocus,
                  hint: '70',
                  min: 20,
                  max: 300,
                ),

                // Heart Rate Card (40 to 200 bpm). Tracked for the app's
                // vitals dashboard (Home screen average) -- not sent to the
                // risk model, since the trained dataset has no heart_rate
                // feature.
                _buildNumericCard(
                  icon: Icons.favorite_rounded,
                  iconColor: const Color(0xFF22D3EE),
                  iconBg: const Color(0xFFE0F7FA),
                  iconAsset: 'assets/images/heart_rate_icon.png',
                  label: 'Heart Rate',
                  unit: 'bpm',
                  controller: _heartRateController,
                  focusNode: _heartRateFocus,
                  hint: '72',
                  min: 40,
                  max: 200,
                ),

                // Systolic BP Card (ap_hi: 60 to 250 mmHg)
                _buildNumericCard(
                  icon: Icons.water_drop_rounded,
                  iconColor: const Color(0xFF10B981),
                  iconBg: const Color(0xFFD1FAE5),
                  iconAsset: 'assets/images/systolic_bp_icon.png',
                  label: 'Systolic Blood Pressure (ap_hi)',
                  unit: 'mmHg',
                  controller: _apHiController,
                  focusNode: _apHiFocus,
                  hint: '120',
                  min: 60,
                  max: 250,
                ),

                // Diastolic BP Card (ap_lo: 30 to 200 mmHg)
                _buildNumericCard(
                  icon: Icons.opacity_rounded,
                  iconColor: const Color(0xFF14B8A6),
                  iconBg: const Color(0xFFCCFBF1),
                  iconAsset: 'assets/images/diastolic_bp_icon.png',
                  label: 'Diastolic Blood Pressure (ap_lo)',
                  unit: 'mmHg',
                  controller: _apLoController,
                  focusNode: _apLoFocus,
                  hint: '80',
                  min: 30,
                  max: 200,
                ),

                // Cholesterol Level Card (1: Normal, 2: Above Normal, 3: Well Above Normal)
                _buildDropdownCard<int>(
                  icon: Icons.bubble_chart_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  iconBg: const Color(0xFFFEF3C7),
                  iconAsset: 'assets/images/cholesterol_icon.png',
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
                  iconAsset: 'assets/images/glucose_icon.png',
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
                  iconAsset: 'assets/images/smoking_icon.png',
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
                  iconAsset: 'assets/images/alcohol_icon.png',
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
                  iconAsset: 'assets/images/physical_activity_icon.png',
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
      ),
    );
  }

  // Helper Widget: Height Input Card with a cm / ft&in unit toggle
  Widget _buildHeightCard() {
    const Color iconColor = Color(0xFF0EA5E9);
    const Color iconBg = Color(0xFFE0F2FE);

    Widget unitChip(String label, String value) {
      final bool isSelected = _heightUnit == value;
      return GestureDetector(
        onTap: () => setState(() => _heightUnit = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? iconColor : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: isSelected ? Colors.white : Colors.blueGrey.shade600,
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).requestFocus(_heightFocus),
      child: Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: iconColor.withValues(alpha: 0.16)),
        boxShadow: [
          BoxShadow(
            color: iconColor.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: Image.asset(
                    'assets/images/height_icon.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      // Falls back to the Material icon if the flat icon
                      // file hasn't been added/renamed yet.
                      return const Icon(Icons.height_rounded, color: iconColor, size: 22);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'Height',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Row(
                children: [
                  unitChip('cm', 'cm'),
                  const SizedBox(width: 6),
                  unitChip('ft & in', 'ft'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_heightUnit == 'cm')
            TextFormField(
              controller: _heightController,
              focusNode: _heightFocus,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
              decoration: InputDecoration(
                hintText: 'e.g. 165',
                suffixText: 'cm',
                hintStyle: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade500,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) return 'Required';
                final numVal = double.tryParse(val.trim());
                if (numVal == null || numVal < 100 || numVal > 250) {
                  return '100-250 cm';
                }
                return null;
              },
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _heightFeetController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: '5',
                      suffixText: 'ft',
                      hintStyle: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade500,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    validator: (val) {
                      if (_heightUnit != 'ft') return null;
                      if (val == null || val.trim().isEmpty) return 'Req';
                      final numVal = double.tryParse(val.trim());
                      if (numVal == null || numVal < 3 || numVal > 8) return '3-8 ft';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _heightInchesController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: '9',
                      suffixText: 'in',
                      hintStyle: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade500,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    validator: (val) {
                      if (_heightUnit != 'ft') return null;
                      if (val == null || val.trim().isEmpty) return null; // optional
                      final numVal = double.tryParse(val.trim());
                      if (numVal == null || numVal < 0 || numVal > 11) return '0-11 in';
                      return null;
                    },
                  ),
                ),
              ],
            ),
        ],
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
    required FocusNode focusNode,
    String? iconAsset,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).requestFocus(focusNode),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          // Light tint of the field's own accent color, instead of plain
          // white, so each card is visually distinct at a glance.
          color: iconColor.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: iconColor.withValues(alpha: 0.16)),
          boxShadow: [
            BoxShadow(
              color: iconColor.withValues(alpha: 0.06),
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
              child: SizedBox(
                width: 22,
                height: 22,
                child: iconAsset == null
                    ? Icon(icon, color: iconColor, size: 22)
                    : Image.asset(
                        iconAsset,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          // Falls back to the Material icon if the flat icon
                          // file hasn't been added/renamed yet, so the form
                          // never breaks over a missing asset.
                          return Icon(icon, color: iconColor, size: 22);
                        },
                      ),
              ),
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
              width: 92,
              child: TextFormField(
                controller: controller,
                focusNode: focusNode,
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
                    color: Colors.grey.shade500,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  errorMaxLines: 2,
                  errorStyle: const TextStyle(fontSize: 10, height: 0.9, color: Colors.redAccent),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Required';
                  final numVal = double.tryParse(val.trim());
                  if (numVal == null) return 'Numbers only';
                  if (numVal < min || numVal > max) {
                    return 'Must be $min-$max';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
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
    String? iconAsset,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: iconColor.withValues(alpha: 0.16)),
        boxShadow: [
          BoxShadow(
            color: iconColor.withValues(alpha: 0.06),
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
            child: SizedBox(
              width: 22,
              height: 22,
              child: iconAsset == null
                  ? Icon(icon, color: iconColor, size: 22)
                  : Image.asset(
                      iconAsset,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        // Falls back to the Material icon if the flat icon
                        // file hasn't been added/renamed yet, so the form
                        // never breaks over a missing asset.
                        return Icon(icon, color: iconColor, size: 22);
                      },
                    ),
            ),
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