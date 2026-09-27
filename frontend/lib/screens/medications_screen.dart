import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'widgets/bottom_fade_scroll.dart';

class MedicationItem {
  final String id;
  final String name;
  final String dosage;
  final String type;
  final String frequency;
  final String time;
  final String description;
  final String status;
  final int colorIndex;

  MedicationItem({
    required this.id,
    required this.name,
    required this.dosage,
    required this.type,
    required this.frequency,
    required this.time,
    required this.description,
    required this.status,
    required this.colorIndex,
  });

  factory MedicationItem.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return MedicationItem(
      id: doc.id,
      name: data['name'] ?? '',
      dosage: data['dosage'] ?? '',
      type: data['type'] ?? 'Tablet',
      frequency: data['frequency'] ?? 'Once daily',
      time: data['time'] ?? '08:00 PM',
      description: data['description'] ?? '',
      status: data['status'] ?? 'Active',
      colorIndex: data['colorIndex'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'dosage': dosage,
      'type': type,
      'frequency': frequency,
      'time': time,
      'description': description,
      'status': status,
      'colorIndex': colorIndex,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}

class MedicationsScreen extends StatefulWidget {
  const MedicationsScreen({super.key});

  @override
  State<MedicationsScreen> createState() => _MedicationsScreenState();
}

class _MedicationsScreenState extends State<MedicationsScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final List<Map<String, dynamic>> _themePalette = [
    {
      'bg': const Color(0xFFE0F2FE),
      'icon': const Color(0xFF0284C7),
      'badge': const Color(0xFFE0F2FE),
      'badgeText': const Color(0xFF0369A1),
      'noteBg': const Color(0xFFF0FDF4),
    },
    {
      'bg': const Color(0xFFF3E8FF),
      'icon': const Color(0xFF9333EA),
      'badge': const Color(0xFFF3E8FF),
      'badgeText': const Color(0xFF7E22CE),
      'noteBg': const Color(0xFFFAF5FF),
    },
    {
      'bg': const Color(0xFFDCFCE7),
      'icon': const Color(0xFF16A34A),
      'badge': const Color(0xFFDCFCE7),
      'badgeText': const Color(0xFF15803D),
      'noteBg': const Color(0xFFF0FDF4),
    },
    {
      'bg': const Color(0xFFFFEDD5),
      'icon': const Color(0xFFEA580C),
      'badge': const Color(0xFFFFEDD5),
      'badgeText': const Color(0xFFC2410C),
      'noteBg': const Color(0xFFFFF7ED),
    },
  ];

  CollectionReference? get _medsCollection {
    final user = _auth.currentUser;
    if (user == null) return null;
    return _firestore.collection('users').doc(user.uid).collection('medications');
  }

  CollectionReference? get _logsCollection {
    final user = _auth.currentUser;
    if (user == null) return null;
    return _firestore.collection('users').doc(user.uid).collection('medication_logs');
  }

  // Mark as Taken
  Future<void> _markAsTaken(MedicationItem med) async {
    if (_medsCollection == null || _logsCollection == null) return;

    try {
      await _logsCollection!.add({
        'medicationId': med.id,
        'medicationName': med.name,
        'dosage': med.dosage,
        'loggedAt': FieldValue.serverTimestamp(),
        'action': 'Taken',
      });

      await _medsCollection!.doc(med.id).delete();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF00A3B5),
            content: Text('${med.name} marked as taken!'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error marking medication taken: $e');
    }
  }

  // Skip Medication
  Future<void> _skipMedication(MedicationItem med) async {
    if (_medsCollection == null || _logsCollection == null) return;
    try {
      await _logsCollection!.add({
        'medicationId': med.id,
        'medicationName': med.name,
        'loggedAt': FieldValue.serverTimestamp(),
        'action': 'Skipped',
      });

      await _medsCollection!.doc(med.id).delete();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.blueGrey,
            content: Text('${med.name} dose skipped.'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (_) {}
  }

  // Delete Medication
  Future<void> _deleteMedication(String id) async {
    if (_medsCollection == null) return;
    await _medsCollection!.doc(id).delete();
  }

  // Add Medication Bottom Sheet
  void _openAddMedicationSheet() {
    final nameController = TextEditingController();
    final dosageController = TextEditingController(text: '100 mg');
    final descController = TextEditingController(text: 'Supports heart health and blood pressure.');
    String selectedType = 'Tablet';
    String selectedFrequency = 'Once daily';
    TimeOfDay selectedTime = const TimeOfDay(hour: 20, minute: 0);
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            String formatTime(TimeOfDay t) {
              final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
              final minute = t.minute.toString().padLeft(2, '0');
              final period = t.period == DayPeriod.am ? 'AM' : 'PM';
              return '${hour.toString().padLeft(2, '0')}:$minute $period';
            }

            return Container(
              padding: EdgeInsets.only(
                left: 22,
                right: 22,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Add New Medication',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 16),

                    _buildInputLabel('Medicine Name'),
                    _buildTextField(nameController, 'e.g. Aspirin, Atorvastatin, Metoprolol'),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildInputLabel('Dosage'),
                              _buildTextField(dosageController, 'e.g. 100 mg, 20 mg'),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildInputLabel('Medicine Type'),
                              Container(
                                height: 48,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey.shade300),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: selectedType,
                                    isExpanded: true,
                                    items: ['Tablet', 'Capsule', 'Syrup', 'Injection'].map((t) {
                                      return DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 13)));
                                    }).toList(),
                                    onChanged: (val) => setSheetState(() => selectedType = val!),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildInputLabel('Frequency'),
                              Container(
                                height: 48,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey.shade300),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: selectedFrequency,
                                    isExpanded: true,
                                    items: ['Once daily', 'Twice daily', 'Thrice daily', 'As needed'].map((f) {
                                      return DropdownMenuItem(value: f, child: Text(f, style: const TextStyle(fontSize: 13)));
                                    }).toList(),
                                    onChanged: (val) => setSheetState(() => selectedFrequency = val!),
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
                              _buildInputLabel('Schedule Time'),
                              InkWell(
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: ctx,
                                    initialTime: selectedTime,
                                  );
                                  if (picked != null) {
                                    setSheetState(() => selectedTime = picked);
                                  }
                                },
                                child: Container(
                                  height: 48,
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey.shade300),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.access_time_rounded, size: 16, color: Color(0xFF00A3B5)),
                                      const SizedBox(width: 6),
                                      Text(
                                        formatTime(selectedTime),
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    _buildInputLabel('Purpose / Doctor Note'),
                    _buildTextField(descController, 'e.g. Lowers cholesterol and supports heart health'),
                    const SizedBox(height: 20),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00A3B5),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        onPressed: isSaving
                            ? null
                            : () async {
                                if (nameController.text.trim().isEmpty) return;
                                setSheetState(() => isSaving = true);

                                try {
                                  final newMed = MedicationItem(
                                    id: '',
                                    name: nameController.text.trim(),
                                    dosage: dosageController.text.trim(),
                                    type: selectedType,
                                    frequency: selectedFrequency,
                                    time: formatTime(selectedTime),
                                    description: descController.text.trim(),
                                    status: 'Active',
                                    colorIndex: DateTime.now().millisecondsSinceEpoch % _themePalette.length,
                                  );

                                  await _medsCollection!.add(newMed.toMap());
                                  if (mounted) Navigator.pop(ctx);
                                } catch (e) {
                                  // Was previously `catch (_) {}` -- silently
                                  // swallowed the real Firestore error (e.g.
                                  // permission-denied), which is why nothing
                                  // ever appeared to happen on save failure.
                                  debugPrint('Error adding medication: $e');
                                  setSheetState(() => isSaving = false);
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        backgroundColor: const Color(0xFFEF4444),
                                        content: Text('Could not save medication: $e'),
                                        duration: const Duration(seconds: 4),
                                      ),
                                    );
                                  }
                                }
                              },
                        child: isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Text(
                                '+ Add to Schedule',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildInputLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: TextField(
        controller: controller,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 12),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color tealHeaderBg = Color(0xFF0A2E36);
    const Color primaryTeal = Color(0xFF00A3B5);
    const Color screenBg = Color(0xFFF6F9FA);
    const Color primaryNavy = Color(0xFF0F172A);

    return Scaffold(
      backgroundColor: tealHeaderBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // 1. Dark Teal Top Header Bar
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
                      'assets/images/medications_icon.png',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          const Icon(Icons.medication_rounded, color: primaryTeal, size: 20),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Medications',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Manage your medicines and stay on track.',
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

            // 2. Main Content Body with Top Rounded Corners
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
                child: StreamBuilder<QuerySnapshot>(
                  stream: _medsCollection?.orderBy('createdAt', descending: true).snapshots(),
                  builder: (context, medSnapshot) {
                    if (medSnapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: primaryTeal));
                    }

                    // Was previously unchecked -- a Firestore read error
                    // (e.g. permission-denied) would just fall through to
                    // an empty list and silently show "0 Active
                    // Medications" forever with no indication anything was
                    // wrong.
                    if (medSnapshot.hasError) {
                      debugPrint('Error loading medications: ${medSnapshot.error}');
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 60),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 32),
                              const SizedBox(height: 10),
                              Text(
                                'Could not load medications:\n${medSnapshot.error}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final docs = medSnapshot.data?.docs ?? [];
                    final List<MedicationItem> medications =
                        docs.map((d) => MedicationItem.fromFirestore(d)).toList();

                    final MedicationItem? nextMed = medications.isNotEmpty ? medications.first : null;

                    return BottomFadeScroll(
            fadeColor: screenBg,
            child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Active Medications Banner Card
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.grey.shade200),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.02),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE0F7FA),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const Icon(Icons.medication_rounded, color: primaryTeal, size: 26),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Active Medications',
                                            style: TextStyle(fontSize: 12, color: Colors.blueGrey, fontWeight: FontWeight.w600),
                                          ),
                                          Text(
                                            '${medications.length}',
                                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: primaryNavy),
                                          ),
                                          const Text(
                                            'Keep taking your medicines as prescribed.',
                                            style: TextStyle(fontSize: 11, color: Colors.blueGrey),
                                          ),
                                        ],
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      onPressed: _openAddMedicationSheet,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: primaryTeal,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      icon: const Icon(Icons.add, size: 16, color: Colors.white),
                                      label: const Text(
                                        'Add Medication',
                                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),

                                if (nextMed != null) ...[
                                  const Divider(height: 24, thickness: 0.8, color: Color(0xFFF1F5F9)),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Next Medication', style: TextStyle(fontSize: 12, color: primaryTeal, fontWeight: FontWeight.bold)),
                                          const SizedBox(height: 2),
                                          Text(nextMed.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: primaryNavy)),
                                          Row(
                                            children: [
                                              const Icon(Icons.access_time, size: 12, color: Colors.grey),
                                              const SizedBox(width: 4),
                                              Text('Today at ${nextMed.time} • ${nextMed.dosage}', style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                                            ],
                                          ),
                                        ],
                                      ),
                                      OutlinedButton(
                                        onPressed: () {},
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          side: const BorderSide(color: Color(0xFFBAE6FD)),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        child: const Row(
                                          children: [
                                            Text('View All', style: TextStyle(color: Color(0xFF0284C7), fontSize: 11.5, fontWeight: FontWeight.bold)),
                                            Icon(Icons.arrow_forward_ios_rounded, size: 10, color: Color(0xFF0284C7)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),

                          const SizedBox(height: 20),

                          const Text(
                            'My Medications',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: primaryNavy),
                          ),
                          const SizedBox(height: 12),

                          // Medication Cards List
                          if (medications.isEmpty)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 40.0),
                                child: Column(
                                  children: [
                                    Icon(Icons.check_circle_outline_rounded, size: 54, color: Colors.blueGrey.shade300),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'No active medications scheduled!',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: primaryNavy),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'All doses taken. Tap "+ Add Medication" to schedule new ones.',
                                      style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade500),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: medications.length,
                              itemBuilder: (context, index) {
                                final med = medications[index];
                                final theme = _themePalette[med.colorIndex % _themePalette.length];

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 14),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Colors.grey.shade200),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.02),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: theme['bg'],
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Icon(Icons.medication_liquid_outlined, color: theme['icon'], size: 24),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Text(
                                                      med.name,
                                                      style: const TextStyle(
                                                        fontSize: 15,
                                                        fontWeight: FontWeight.bold,
                                                        color: primaryNavy,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: theme['badge'],
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        med.dosage,
                                                        style: TextStyle(
                                                          color: theme['badgeText'],
                                                          fontSize: 10.5,
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  med.type,
                                                  style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600),
                                                ),
                                                const SizedBox(height: 6),
                                                Row(
                                                  children: [
                                                    const Icon(Icons.calendar_today_outlined, size: 12, color: Colors.grey),
                                                    const SizedBox(width: 4),
                                                    Text(med.frequency, style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                                                    const SizedBox(width: 10),
                                                    const Icon(Icons.access_time_rounded, size: 12, color: Colors.grey),
                                                    const SizedBox(width: 4),
                                                    Text(med.time, style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFDCFCE7),
                                                      borderRadius: BorderRadius.circular(10),
                                                    ),
                                                    child: const Row(
                                                      children: [
                                                        CircleAvatar(radius: 3, backgroundColor: Color(0xFF16A34A)),
                                                        SizedBox(width: 4),
                                                        Text('Active', style: TextStyle(color: Color(0xFF15803D), fontSize: 10.5, fontWeight: FontWeight.bold)),
                                                      ],
                                                    ),
                                                  ),
                                                  PopupMenuButton<String>(
                                                    icon: const Icon(Icons.more_vert_rounded, size: 18, color: Colors.grey),
                                                    onSelected: (val) {
                                                      if (val == 'delete') _deleteMedication(med.id);
                                                    },
                                                    itemBuilder: (context) => [
                                                      const PopupMenuItem(
                                                        value: 'delete',
                                                        child: Text('Delete Medication', style: TextStyle(color: Colors.red, fontSize: 12)),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),

                                      if (med.description.isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: theme['noteBg'],
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            med.description,
                                            style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade700),
                                          ),
                                        ),
                                      ],

                                      const SizedBox(height: 12),
                                      const Divider(height: 1, thickness: 0.8, color: Color(0xFFF1F5F9)),
                                      const SizedBox(height: 10),

                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: () => _skipMedication(med),
                                              style: OutlinedButton.styleFrom(
                                                padding: const EdgeInsets.symmetric(vertical: 10),
                                                side: BorderSide(color: Colors.blueGrey.shade200),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                              ),
                                              icon: const Icon(Icons.skip_next_rounded, size: 16, color: primaryNavy),
                                              label: const Text('Skip', style: TextStyle(color: primaryNavy, fontWeight: FontWeight.bold, fontSize: 12.5)),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: ElevatedButton.icon(
                                              onPressed: () => _markAsTaken(med),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: primaryTeal,
                                                elevation: 0,
                                                padding: const EdgeInsets.symmetric(vertical: 10),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                              ),
                                              icon: const Icon(Icons.check_circle_outline_rounded, size: 16, color: Colors.white),
                                              label: const Text('Taken', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12.5)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),

                          const SizedBox(height: 10),

                          // 3. 100% Dynamic Medication Adherence Stream
                          // 3. Dynamic 7-Day Medication Adherence Stream
StreamBuilder<QuerySnapshot>(
  stream: _logsCollection
      ?.where(
        'loggedAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(
          DateTime.now().subtract(const Duration(days: 7)),
        ),
      )
      .snapshots(),
  builder: (context, logSnapshot) {
    final logDocs = logSnapshot.data?.docs ?? [];
    int takenCount = 0;
    int totalLoggedDoses = logDocs.length;

    for (var doc in logDocs) {
      final data = doc.data() as Map<String, dynamic>? ?? {};
      if (data['action'] == 'Taken') {
        takenCount++;
      }
    }

    final int percentage = totalLoggedDoses == 0
        ? 100
        : ((takenCount / totalLoggedDoses) * 100).round();

    final double progressValue = totalLoggedDoses == 0
        ? 1.0
        : (takenCount / totalLoggedDoses).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(
                  value: progressValue,
                  strokeWidth: 4.5,
                  color: primaryTeal,
                  backgroundColor: const Color(0xFFE2E8F0),
                ),
              ),
              Text(
                '$percentage%',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: primaryNavy,
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Medication Adherence',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: primaryNavy,
                  ),
                ),
                const Text(
                  'This Week',
                  style: TextStyle(
                    fontSize: 11,
                    color: primaryTeal,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  totalLoggedDoses == 0
                      ? 'No doses logged this week.'
                      : "You've taken $takenCount of $totalLoggedDoses doses in the last 7 days.",
                  style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
                ),
              ],
            ),
          ),
          Icon(
            Icons.calendar_month_outlined,
            color: Colors.blueGrey.shade400,
            size: 24,
          ),
        ],
      ),
    );
  },
),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
          );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}