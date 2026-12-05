import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'services/prediction_service.dart';
import 'services/report_service.dart';
import 'services/health_data_service.dart';
import 'ai_prediction_result_screen.dart';
import 'widgets/bottom_fade_scroll.dart';

class AddHealthDataScreen extends StatefulWidget {
  /// When provided, the form opens in "Edit & Recalculate" mode: every field
  /// is pre-filled from a previous result so the user only changes what they
  /// want and gets a new risk score (no retyping everything).
  final Map<String, dynamic>? initialInputs;

  const AddHealthDataScreen({super.key, this.initialInputs});

  @override
  State<AddHealthDataScreen> createState() => _AddHealthDataScreenState();
}

class _AddHealthDataScreenState extends State<AddHealthDataScreen> {
  final _formKey = GlobalKey<FormState>();
  final PredictionService _predictionService = PredictionService();
  final HealthDataService _healthDataService = HealthDataService();
  bool _isLoading = false;

  // Report upload (AI auto-fill)
  final ReportService _reportService = ReportService();
  bool _isReadingReport = false;
  List<String> _autoFilledLabels = [];
  List<String> _notFoundLabels = [];

  // Toggle Tab
  int _selectedTab = 0; // 0: Manual Input, 1: Sensor Stream
  bool _sensorCaptureActive = false;
  bool _sensorVitalsLoaded = false;
  bool _sensorPairedToAccount = false;
  bool _sensorPairingActive = false;
  String _sensorPairingMessage =
      'Connect this ESP32 to your account to receive its readings.';
  String _sensorCaptureMessage =
      'Place your fingertip over the sensor window and keep it still. Start a reading when you are ready.';
  int? _capturedSensorHeartRate;
  double? _capturedSensorSpo2;
  int _sensorCaptureSession = 0;

  // Controllers for Numeric Inputs
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _heightFeetController = TextEditingController();
  final TextEditingController _heightInchesController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _heartRateController = TextEditingController();
  final TextEditingController _spo2Controller = TextEditingController();
  final TextEditingController _apHiController = TextEditingController();
  final TextEditingController _apLoController = TextEditingController();
  final TextEditingController _totalCholesterolController =
      TextEditingController();
  final TextEditingController _fastingGlucoseController =
      TextEditingController();

  // Scroll indicator for the form.
  final ScrollController _scrollController = ScrollController();

  // One FocusNode per numeric field so tapping ANYWHERE on a card (not just
  // the tiny number itself) focuses that field's keyboard input.
  final FocusNode _ageFocus = FocusNode();
  final FocusNode _heightFocus = FocusNode();
  final FocusNode _weightFocus = FocusNode();
  final FocusNode _heartRateFocus = FocusNode();
  final FocusNode _spo2Focus = FocusNode();
  final FocusNode _apHiFocus = FocusNode();
  final FocusNode _apLoFocus = FocusNode();

  // Height can be entered in cm or ft/in -- always converted to cm before
  // it's sent to the backend, since the ML model expects height_cm.
  String _heightUnit = 'cm'; // 'cm' | 'ft'

  // Categorical Parameters (Mapped to ML Dataset Values)
  int _gender = 2; // 1: Female, 2: Male
  int _cholesterol = 1; // 1: Normal, 2: Above Normal, 3: Well Above Normal
  int _glucose = 1; // 1: Normal, 2: Above Normal, 3: Well Above Normal
  bool _cholesterolNumericMode = false;
  bool _glucoseNumericMode = false;
  int _smoke = 0; // 0: No, 1: Yes
  int _alco = 0; // 0: No, 1: Yes
  int _active = 1; // 0: No, 1: Yes

  // Age/gender are pulled from the user's profile (saved at signup) so
  // they never have to type them again.
  bool _ageFromProfile = false; // true = auto-filled from profile, read-only
  bool _genderFromProfile = false; // true = auto-filled from profile, read-only
  bool _loadingProfile = true;

  bool get _isEditMode => widget.initialInputs != null;

  int _cholesterolCategoryForPrediction() {
    if (!_cholesterolNumericMode) return _cholesterol;
    final value = double.parse(_totalCholesterolController.text.trim());
    if (value < 200) return 1;
    if (value < 240) return 2;
    return 3;
  }

  int _glucoseCategoryForPrediction() {
    if (!_glucoseNumericMode) return _glucose;
    final value = double.parse(_fastingGlucoseController.text.trim());
    if (value <= 99) return 1;
    if (value <= 125) return 2;
    return 3;
  }

  @override
  void initState() {
    super.initState();
    if (_isEditMode) {
      // Pre-fill everything from the previous result, then let the profile
      // override age & gender so they stay locked (from signup/profile) even
      // in edit mode. If the profile has no age/gender (very old accounts),
      // the pre-filled values simply stay editable.
      _prefillFromInputs(widget.initialInputs!);
      _loadProfileData();
    } else {
      _loadProfileData();
    }
    unawaited(_refreshSensorPairingStatus());
  }

  void _prefillFromInputs(Map<String, dynamic> d) {
    String fmt(dynamic v) {
      if (v is! num) return '';
      return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    }

    int pick(dynamic v, int fallback, int min, int max) =>
        v is num ? v.toInt().clamp(min, max).toInt() : fallback;

    _ageController.text = fmt(d['age_years']);
    _heightController.text = fmt(d['height_cm']);
    _weightController.text = fmt(d['weight_kg']);
    _apHiController.text = fmt(d['ap_hi']);
    _apLoController.text = fmt(d['ap_lo']);
    _gender = pick(d['gender'], 2, 1, 2);
    _cholesterol = pick(d['cholesterol'], 1, 1, 3);
    _glucose = pick(d['gluc'], 1, 1, 3);
    _smoke = pick(d['smoke'], 0, 0, 1);
    _alco = pick(d['alco'], 0, 0, 1);
    _active = pick(d['active'], 1, 0, 1);
    _loadingProfile = false;
  }

  /// Calculates age from a DOB string saved as "dd / mm / yyyy"
  /// (format used by PersonalInformationScreen). Returns null if invalid.
  int? _ageFromDob(String? dobStr) {
    if (dobStr == null || dobStr.trim().isEmpty) return null;
    final parts = dobStr.split('/').map((e) => e.trim()).toList();
    if (parts.length != 3) return null;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null) return null;
    final dob = DateTime(y, m, d);
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age;
  }

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;

  /// Listens LIVE to users/{uid} so age/gender stay in sync with the
  /// Personal Information screen. Age is calculated from DOB when available
  /// (always fresh), otherwise falls back to the age saved at signup. If
  /// neither exists (very old accounts), the field stays editable.
  void _loadProfileData() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() => _loadingProfile = false);
      return;
    }
    _profileSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((doc) {
      final data = doc.data();
      if (data == null || !mounted) return;

      final int? age = _ageFromDob(data['dob']?.toString()) ??
          (data['age'] as num?)?.toInt();
      final g = data['gender'];

      setState(() {
        if (age != null && age >= 1 && age <= 120) {
          _ageController.text = age.toString();
          _ageFromProfile = true;
        }
        // 'Other' has no ML-model equivalent, so it stays selectable.
        if (g == 'Male') {
          _gender = 2;
          _genderFromProfile = true;
        } else if (g == 'Female') {
          _gender = 1;
          _genderFromProfile = true;
        }
        _loadingProfile = false;
      });
    }, onError: (e) {
      debugPrint('Error loading profile for health form: $e');
      if (mounted) setState(() => _loadingProfile = false);
    });
  }

  /// Starts a user-guided capture. The ESP32 continuously posts readings;
  /// the app waits for a new device reading created after the user tapped.
  /// Only HR and SpO2 are copied into the form; all other fields stay manual.
  Future<void> _captureSensorVitals() async {
    if (_sensorCaptureActive) return;
    if (!_sensorPairedToAccount) {
      setState(() {
        _sensorCaptureMessage =
            'Pair the ESP32 to this account first. Tap Connect Sensor, then press BOOT on the powered ESP32.';
      });
      return;
    }
    if (FirebaseAuth.instance.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in before reading the sensor.')),
      );
      return;
    }

    final session = ++_sensorCaptureSession;
    final startedAt = DateTime.now().toUtc();
    setState(() {
      _sensorCaptureActive = true;
      _sensorCaptureMessage =
          'Request in progress. Keep your fingertip centered over the sensor window and hold still while the device checks for a stable signal.';
    });

    final deadline = DateTime.now().add(const Duration(seconds: 100));
    while (mounted &&
        session == _sensorCaptureSession &&
        DateTime.now().isBefore(deadline)) {
      try {
        final rows = await _healthDataService.fetchReadings(limit: 100);
        if (!mounted || session != _sensorCaptureSession) return;
        Map<String, dynamic>? freshDeviceReading;
        for (final row in rows) {
          if (row['source']?.toString() != 'esp32_max30102') continue;
          final rawDate = row['created_at'] ?? row['createdAt'];
          final createdAt = rawDate is Timestamp
              ? rawDate.toDate().toUtc()
              : DateTime.tryParse(rawDate?.toString() ?? '')?.toUtc();
          if (createdAt != null && !createdAt.isBefore(startedAt)) {
            freshDeviceReading = row;
            break;
          }
        }

        final rawHeartRate = freshDeviceReading?['heart_rate'];
        final rawSpo2 = freshDeviceReading?['spo2_percent'];
        if (rawHeartRate is num && rawSpo2 is num) {
          final heartRate = rawHeartRate.round();
          final spo2 = rawSpo2.toDouble();
          if (heartRate >= 30 && heartRate <= 250 && spo2 >= 50 && spo2 <= 100) {
            _heartRateController.text = heartRate.toString();
            _spo2Controller.text = spo2 == spo2.roundToDouble()
                ? spo2.toInt().toString()
                : spo2.toStringAsFixed(1);
            setState(() {
              _capturedSensorHeartRate = heartRate;
              _capturedSensorSpo2 = spo2;
              _sensorVitalsLoaded = true;
              _sensorCaptureActive = false;
              _sensorCaptureMessage =
                  'A valid sensor reading was received: $heartRate bpm • ${spo2.toStringAsFixed(0)}% SpO₂. This confirms the sensor got a usable signal. Check the values, then complete the other fields manually.';
            });
            return;
          }
        }
      } catch (e) {
        if (!mounted || session != _sensorCaptureSession) return;
        setState(() {
          _sensorCaptureActive = false;
          _sensorCaptureMessage =
              'The app could not reach the sensor service. Check that the backend and ESP32 are connected, then try again.';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade600,
            content: Text(e.toString().replaceFirst('Exception: ', '')),
          ),
        );
        return;
      }

      if (!mounted || session != _sensorCaptureSession) return;
      setState(() {
        _sensorCaptureMessage =
            'Still processing: no fresh reading has arrived yet. Keep your fingertip centered and still. The device may take up to 30 seconds to send its next stable reading.';
      });
      await Future<void>.delayed(const Duration(seconds: 3));
    }

    if (mounted && session == _sensorCaptureSession) {
      setState(() {
        _sensorCaptureActive = false;
        _sensorCaptureMessage =
            'No fresh reading arrived. Reposition your fingertip over the sensor window and keep it still. Also check that the sensor and ESP32 are powered and connected, then try again.';
      });
    }
  }

  Future<void> _refreshSensorPairingStatus() async {
    try {
      final paired = await _healthDataService.isDevicePairedToCurrentUser();
      if (!mounted) return;
      setState(() {
        _sensorPairedToAccount = paired;
        _sensorPairingMessage = paired
            ? 'This sensor is connected to your account. New readings will be saved here.'
            : 'Tap Connect Sensor, then press BOOT once on the powered ESP32.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sensorPairingMessage =
            'Could not check the sensor connection. Check the backend and try again.';
      });
      debugPrint('Could not load IoT pairing state: $e');
    }
  }

  Future<void> _startSensorPairing() async {
    if (_sensorPairingActive) return;
    if (FirebaseAuth.instance.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in before connecting the sensor.')),
      );
      return;
    }

    setState(() {
      _sensorPairingActive = true;
      _sensorPairingMessage = 'Starting a secure pairing request…';
    });

    try {
      final pairing = await _healthDataService.startDevicePairing();
      final sessionId = pairing['session_id']?.toString();
      final timeoutSeconds =
          (pairing['expires_in_seconds'] as num?)?.toInt() ?? 120;
      if (sessionId == null || sessionId.isEmpty) {
        throw Exception('The backend did not return a pairing session.');
      }

      if (!mounted) return;
      setState(() {
        _sensorPairingMessage =
            'Pairing request is active. Press BOOT once on the ESP32 now. This request expires in 2 minutes.';
      });

      final deadline = DateTime.now().add(Duration(seconds: timeoutSeconds));
      while (mounted && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(seconds: 2));
        final status = await _healthDataService.getDevicePairingStatus(
          sessionId: sessionId,
        );
        if (!mounted) return;
        if (status['paired'] == true) {
          setState(() {
            _sensorPairedToAccount = true;
            _sensorPairingActive = false;
            _sensorPairingMessage =
                'Sensor connected. New readings will be saved to this account.';
          });
          return;
        }
        if (status['status'] == 'expired') break;
      }

      if (!mounted) return;
      setState(() {
        _sensorPairingActive = false;
        _sensorPairingMessage =
            'Pairing timed out. Tap Connect Sensor and press BOOT again.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sensorPairingActive = false;
        _sensorPairingMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _disconnectSensor() async {
    final shouldDisconnect = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Disconnect sensor?'),
        content: const Text(
          'New readings from this ESP32 will no longer be saved to your account until it is paired again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
    if (shouldDisconnect != true) return;

    try {
      await _healthDataService.unpairDevice();
      if (!mounted) return;
      setState(() {
        _sensorPairedToAccount = false;
        _sensorPairingMessage =
            'Sensor disconnected. Pair it again whenever you are ready.';
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  void _selectManualInput() {
    _sensorCaptureSession++; // Stop any active polling loop.
    setState(() {
      _selectedTab = 0;
      _sensorCaptureActive = false;
    });
  }

  Widget _buildDevicePairingCard() {
    final paired = _sensorPairedToAccount;
    final pairing = _sensorPairingActive;
    final accent = paired ? const Color(0xFF0F9D8A) : const Color(0xFF0082FB);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paired ? const Color(0xFFE8F8F5) : const Color(0xFFEFF7FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                paired ? Icons.link_rounded : Icons.bluetooth_searching_rounded,
                color: accent,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  paired ? 'Sensor connected' : 'Connect your ESP32 sensor',
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              if (pairing)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            _sensorPairingMessage,
            style: TextStyle(color: Colors.blueGrey.shade700, height: 1.4),
          ),
          if (pairing) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: const LinearProgressIndicator(
                minHeight: 4,
                backgroundColor: Color(0xFFD7E9FA),
                color: Color(0xFF0082FB),
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: paired
                ? OutlinedButton.icon(
                    onPressed: _disconnectSensor,
                    icon: const Icon(Icons.link_off_rounded),
                    label: const Text('Disconnect Sensor'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0F766E),
                      side: const BorderSide(color: Color(0xFF0F9D8A)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  )
                : FilledButton.icon(
                    onPressed: pairing ? null : _startSensorPairing,
                    icon: const Icon(Icons.sensors_rounded),
                    label: Text(pairing ? 'Waiting for ESP32…' : 'Connect Sensor'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0082FB),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
          ),
          if (!paired) ...[
            const SizedBox(height: 8),
            Text(
              'Pressing BOOT links the sensor to this account. Future readings move here; existing history stays with its original account.',
              style: TextStyle(fontSize: 11, height: 1.35, color: Colors.blueGrey.shade600),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSensorCaptureCard() {
    final hasReading = _sensorVitalsLoaded;
    final isProcessing = _sensorCaptureActive;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hasReading
            ? const Color(0xFFE8F8F5)
            : isProcessing
                ? const Color(0xFFEAF4FF)
                : const Color(0xFFEFF7FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasReading
              ? const Color(0xFF7ADBCB)
              : isProcessing
                  ? const Color(0xFF0082FB).withValues(alpha: 0.5)
                  : const Color(0xFF0082FB).withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasReading
                    ? Icons.check_circle_rounded
                    : isProcessing
                        ? Icons.fingerprint_rounded
                        : Icons.sensors_rounded,
                color: hasReading
                    ? const Color(0xFF0F9D8A)
                    : const Color(0xFF0082FB),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  hasReading
                      ? 'Stable sensor reading received'
                      : isProcessing
                          ? 'Checking sensor signal'
                          : 'Read from MAX30102 sensor',
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              if (_sensorCaptureActive)
                const SizedBox(
                  width: 19,
                  height: 19,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (isProcessing) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: const LinearProgressIndicator(
                minHeight: 5,
                backgroundColor: Color(0xFFD7E9FA),
                color: Color(0xFF0082FB),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            _sensorCaptureMessage,
            style: TextStyle(color: Colors.blueGrey.shade700, height: 1.4),
          ),
          if (!hasReading) ...[
            const SizedBox(height: 12),
            _buildSensorGuidanceRow(
              Icons.fingerprint_rounded,
              'Place your fingertip over the sensor window.',
            ),
            const SizedBox(height: 7),
            _buildSensorGuidanceRow(
              Icons.pan_tool_alt_rounded,
              'Keep your finger still while the sensor checks the signal.',
            ),
            const SizedBox(height: 7),
            _buildSensorGuidanceRow(
              Icons.cloud_download_outlined,
              'A valid reading will appear here when it reaches the app.',
            ),
          ],
          const SizedBox(height: 12),
          if (!_sensorCaptureActive)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _captureSensorVitals,
                icon: Icon(hasReading ? Icons.refresh_rounded : Icons.play_arrow_rounded),
                label: Text(hasReading ? 'Read Again' : 'Start Sensor Reading'),
                style: FilledButton.styleFrom(
                  backgroundColor: hasReading
                      ? const Color(0xFF0F9D8A)
                      : const Color(0xFF0082FB),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          if (hasReading) ...[
            const SizedBox(height: 8),
            Text(
              'Only Heart Rate and SpO₂ are filled automatically. Enter the remaining health details yourself.',
              style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSensorGuidanceRow(IconData icon, String label) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: const Color(0xFF1673C9)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: Colors.blueGrey.shade700,
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    _ageController.dispose();
    _heightController.dispose();
    _heightFeetController.dispose();
    _heightInchesController.dispose();
    _weightController.dispose();
    _heartRateController.dispose();
    _spo2Controller.dispose();
    _apHiController.dispose();
    _apLoController.dispose();
    _totalCholesterolController.dispose();
    _fastingGlucoseController.dispose();
    _scrollController.dispose();
    _ageFocus.dispose();
    _heightFocus.dispose();
    _weightFocus.dispose();
    _heartRateFocus.dispose();
    _spo2Focus.dispose();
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
        'cholesterol': _cholesterolCategoryForPrediction(),
        'gluc': _glucoseCategoryForPrediction(),
        'smoke': _smoke,
        'alco': _alco,
        'active': _active,
      };

      setState(() => _isLoading = true);

      try {
        // Save monitoring vitals through the authenticated backend. HR and
        // SpO2 remain outside the ML prediction payload because the model
        // was not trained with these features.
        await _healthDataService.addReading(
          // The ESP32 already saved the captured pair. Avoid writing that
          // same pair a second time; still save it if the user edited it.
          heartRate: _sensorVitalsLoaded &&
                  int.tryParse(_heartRateController.text.trim()) ==
                      _capturedSensorHeartRate
              ? null
              : int.tryParse(_heartRateController.text.trim()),
          spo2Percent: _sensorVitalsLoaded &&
                  double.tryParse(_spo2Controller.text.trim()) ==
                      _capturedSensorSpo2
              ? null
              : double.tryParse(_spo2Controller.text.trim()),
          systolic: double.tryParse(_apHiController.text.trim()),
          diastolic: double.tryParse(_apLoController.text.trim()),
          weightKg: double.tryParse(_weightController.text.trim()),
        );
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
              predictionId: result['prediction_id']?.toString(),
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

  // ---------------------------------------------------------------------
  // Upload a medical report -> AI reads it -> form fields are pre-filled.
  // Nothing is saved here: the user reviews/edits and taps Save as usual.
  // ---------------------------------------------------------------------
  void _showReportSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_rounded),
                title: const Text('Choose PDF / image file'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickReportFile();
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_rounded),
                title: const Text('Take a photo of the report'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickReportImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: const Text('Choose from gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickReportImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickReportFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
        withData: true, // bytes in memory -> works on mobile and web
      );
      if (result == null || result.files.isEmpty) return;
      final f = result.files.first;
      if (f.bytes == null) {
        _showReportError('Could not read the selected file.');
        return;
      }
      await _extractFromReport(f.bytes!, f.name);
    } catch (e) {
      _showReportError('Could not open the file picker.');
    }
  }

  Future<void> _pickReportImage(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 2200,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final name = picked.name.isNotEmpty ? picked.name : 'report.jpg';
      await _extractFromReport(bytes, name);
    } catch (e) {
      _showReportError('Could not access the camera/gallery.');
    }
  }

  void _showReportError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(backgroundColor: Colors.red.shade600, content: Text(msg)),
    );
  }

  String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  Future<void> _extractFromReport(Uint8List bytes, String filename) async {
    setState(() => _isReadingReport = true);
    try {
      final r = await _reportService.extractFromReport(bytes, filename);
      if (!mounted) return;

      final filled = <String>[];
      final notFound = <String>[];

      setState(() {
        void setNum(double? v, TextEditingController c, String label) {
          if (v != null) {
            c.text = _fmtNum(v);
            filled.add(label);
          } else {
            notFound.add(label);
          }
        }

        if (r.heightCm != null) {
          _heightUnit = 'cm';
          _heightController.text = _fmtNum(r.heightCm!);
          filled.add('Height');
        } else {
          notFound.add('Height');
        }
        setNum(r.weightKg, _weightController, 'Weight');
        setNum(r.apHi, _apHiController, 'Systolic BP');
        setNum(r.apLo, _apLoController, 'Diastolic BP');
        if (!_isEditMode) setNum(r.heartRate, _heartRateController, 'Heart Rate');

        if (r.cholesterol != null) {
          _cholesterol = r.cholesterol!.clamp(1, 3).toInt();
          filled.add('Cholesterol');
        } else {
          notFound.add('Cholesterol');
        }
        if (r.gluc != null) {
          _glucose = r.gluc!.clamp(1, 3).toInt();
          filled.add('Glucose');
        } else {
          notFound.add('Glucose');
        }

        _autoFilledLabels = filled;
        _notFoundLabels = notFound;
        _isReadingReport = false;
      });

      if (filled.isEmpty) {
        _showReportError(
            'No health values were found in this report. Please enter them manually.');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isReadingReport = false);
      _showReportError(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Widget _buildReportUploadCard() {
    const Color primaryBlue = Color(0xFF0082FB);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: primaryBlue.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.document_scanner_rounded, color: primaryBlue, size: 22),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Auto-fill from a medical report',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Upload a lab report or BP/vitals sheet (PDF or photo). AI reads '
            'the values and fills the form below. You can review and edit '
            'everything before saving.',
            style: TextStyle(fontSize: 12, height: 1.4, color: Colors.blueGrey.shade700),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _isReadingReport ? null : _showReportSourceSheet,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: primaryBlue, width: 1.4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: _isReadingReport
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: primaryBlue),
                    )
                  : const Icon(Icons.upload_file_rounded, color: primaryBlue, size: 20),
              label: Text(
                _isReadingReport ? 'Reading report...' : 'Upload Report',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: primaryBlue,
                ),
              ),
            ),
          ),
          if (_autoFilledLabels.isNotEmpty || _notFoundLabels.isNotEmpty) ...[
            const SizedBox(height: 12),
            if (_autoFilledLabels.isNotEmpty)
              Text(
                'Filled from report: ${_autoFilledLabels.join(', ')}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0D9488),
                ),
              ),
            if (_notFoundLabels.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Not found (enter manually): ${_notFoundLabels.join(', ')}',
                style: TextStyle(fontSize: 12, color: Colors.orange.shade800),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              'Please verify the values. Smoking, alcohol and activity are not in reports, so set them manually.',
              style: TextStyle(fontSize: 11.5, color: Colors.blueGrey.shade600),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLabInputCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String iconAsset,
    required String label,
    required String categoryHint,
    required int categoryValue,
    required ValueChanged<int?> onCategoryChanged,
    required bool numericMode,
    required ValueChanged<bool> onNumericModeChanged,
    required TextEditingController numberController,
    required String numberLabel,
    required double minValue,
    required double maxValue,
    required String thresholdHint,
    required int Function(double) mapToCategory,
  }) {
    const primaryBlue = Color(0xFF0082FB);
    final parsed = double.tryParse(numberController.text.trim());
    final mappedCategory = parsed != null && parsed >= minValue && parsed <= maxValue
        ? mapToCategory(parsed)
        : null;
    final mappedLabel = switch (mappedCategory) {
      1 => 'Normal (1)',
      2 => 'Above Normal (2)',
      3 => 'Well Above Normal (3)',
      _ => null,
    };

    Widget modeButton(String text, bool selected, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? primaryBlue : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : Colors.blueGrey.shade700,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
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
                    iconAsset,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) =>
                        Icon(icon, color: iconColor, size: 22),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      numericMode ? numberLabel : label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      numericMode ? 'Enter a lab result in mg/dL' : categoryHint,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0).withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                modeButton(
                  'Select category',
                  !numericMode,
                  () => onNumericModeChanged(false),
                ),
                modeButton(
                  'Enter mg/dL',
                  numericMode,
                  () => onNumericModeChanged(true),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (numericMode) ...[
            TextFormField(
              controller: numberController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: numberLabel,
                suffixText: 'mg/dL',
                hintText: 'Enter the value from your lab report',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.blueGrey.shade100),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.blueGrey.shade100),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
              validator: (text) {
                if (text == null || text.trim().isEmpty) {
                  return 'Enter a value in mg/dL';
                }
                final value = double.tryParse(text.trim());
                if (value == null || !value.isFinite) {
                  return 'Enter numbers only';
                }
                if (value < minValue || value > maxValue) {
                  return 'Enter a value from ${minValue.toInt()} to ${maxValue.toInt()} mg/dL';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            Text(
              thresholdHint,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: Colors.blueGrey.shade700,
              ),
            ),
            if (mappedLabel != null) ...[
              const SizedBox(height: 7),
              Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded,
                      size: 16, color: Color(0xFF0D9488)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Prediction category: $mappedLabel',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0D756B),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ] else ...[
            Text(
              'Choose a category',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.blueGrey.shade700,
              ),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<int>(
              value: categoryValue,
              isDense: true,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.blueGrey.shade100),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.blueGrey.shade100),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
              items: const [
                DropdownMenuItem(value: 1, child: Text('Normal (1)')),
                DropdownMenuItem(value: 2, child: Text('Above Normal (2)')),
                DropdownMenuItem(value: 3, child: Text('Well Above Normal (3)')),
              ],
              onChanged: onCategoryChanged,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryBlue = Color(0xFF0082FB);
    const Color surfaceBg = Color(0xFFF8FAFC);
    const Color primaryNavy = Color(0xFF0F172A);

    return Scaffold(
      backgroundColor: surfaceBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFF1F7FF),
                    Color(0xFFFAFCFF),
                    Color(0xFFF1FAF9),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 90,
            right: -95,
            child: Container(
              width: 250,
              height: 250,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x250082FB), Color(0x000082FB)],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 35,
            left: -115,
            child: Container(
              width: 290,
              height: 290,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x1C14B8A6), Color(0x0014B8A6)],
                ),
              ),
            ),
          ),
          SafeArea(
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
                            Text(
                              _isEditMode ? 'Edit & Recalculate' : 'Add Health Data',
                              style: const TextStyle(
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
                          onTap: _selectManualInput,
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
                          onTap: () {
                            setState(() => _selectedTab = 1);
                            _captureSensorVitals();
                          },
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

                if (_selectedTab == 1) ...[
                  _buildDevicePairingCard(),
                  _buildSensorCaptureCard(),
                ],

                if (_isEditMode) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: primaryBlue.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.edit_note_rounded, color: primaryBlue, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Values are pre-filled from your previous result. '
                            'Age and gender come from your profile. Change any '
                            'other value and tap "Recalculate Risk" to see a new score.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color: Colors.blueGrey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Upload report -> AI auto-fill
                _buildReportUploadCard(),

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
                  readOnly: _ageFromProfile,
                  helperText: _ageFromProfile ? '(from your profile)' : null,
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
                  readOnly: _genderFromProfile,
                  readOnlyLabel: _gender == 1 ? 'Female' : 'Male',
                  helperText: _genderFromProfile ? '(from your profile)' : null,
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
                if (!_isEditMode)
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

                // Pulse oximeter oxygen saturation. This is logged for
                // monitoring and the dashboard, never sent to the CVD model.
                if (!_isEditMode)
                  _buildNumericCard(
                    icon: Icons.air_rounded,
                    iconColor: const Color(0xFF0F9D9A),
                    iconBg: const Color(0xFFDDF7F4),
                    label: 'Oxygen Saturation (SpO₂)',
                    unit: '%',
                    controller: _spo2Controller,
                    focusNode: _spo2Focus,
                    hint: '98',
                    min: 50,
                    max: 100,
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

                // Category input is preserved for compatibility with the
                // model; lab values are converted to one of these categories.
                _buildLabInputCard(
                  icon: Icons.bubble_chart_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  iconBg: const Color(0xFFFEF3C7),
                  iconAsset: 'assets/images/cholesterol_icon.png',
                  label: 'Cholesterol Level',
                  categoryHint: 'Choose the level from your report',
                  categoryValue: _cholesterol,
                  onCategoryChanged: (val) =>
                      setState(() => _cholesterol = val ?? 1),
                  numericMode: _cholesterolNumericMode,
                  onNumericModeChanged: (value) =>
                      setState(() => _cholesterolNumericMode = value),
                  numberController: _totalCholesterolController,
                  numberLabel: 'Total Cholesterol',
                  minValue: 50,
                  maxValue: 500,
                  thresholdHint:
                      'For prediction conversion only: <200 = Normal, '
                      '200–239 = Above Normal, ≥240 = Well Above Normal. '
                      'Enter total cholesterol, not HDL or LDL. This is not a diagnosis.',
                  mapToCategory: (value) =>
                      value < 200 ? 1 : (value < 240 ? 2 : 3),
                ),

                _buildLabInputCard(
                  icon: Icons.bloodtype_rounded,
                  iconColor: const Color(0xFFF97316),
                  iconBg: const Color(0xFFFFEDD5),
                  iconAsset: 'assets/images/glucose_icon.png',
                  label: 'Glucose Level',
                  categoryHint: 'Use for fasting or random readings',
                  categoryValue: _glucose,
                  onCategoryChanged: (val) => setState(() => _glucose = val ?? 1),
                  numericMode: _glucoseNumericMode,
                  onNumericModeChanged: (value) =>
                      setState(() => _glucoseNumericMode = value),
                  numberController: _fastingGlucoseController,
                  numberLabel: 'Fasting Glucose',
                  minValue: 20,
                  maxValue: 1000,
                  thresholdHint:
                      'Fasting readings only: ≤99 = Normal, 100–125 = '
                      'Above Normal, ≥126 = Well Above Normal. For random '
                      'readings, use category mode. This is not a diagnosis.',
                  mapToCategory: (value) =>
                      value <= 99 ? 1 : (value <= 125 ? 2 : 3),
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

                // Save Data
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
                        : Text(
                            _isEditMode ? 'Recalculate Risk' : 'Save Data',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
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
        ],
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
    bool readOnly = false,
    String? helperText,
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
                    helperText ?? '($unit)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: readOnly
                          ? const Color(0xFF0D9488)
                          : const Color(0xFF94A3B8),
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
                readOnly: readOnly,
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
    bool readOnly = false,
    String? readOnlyLabel,
    String? helperText,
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
                  helperText ?? '($unit)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: readOnly
                        ? const Color(0xFF0D9488)
                        : const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
          if (readOnly)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                readOnlyLabel ?? '',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            )
          else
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
