import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../services/appointments_service.dart';
import '../services/pdf_report_service.dart';
import 'reschedule_appointment_screen.dart';

class AppointmentDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> appointment;
  final bool isDoctor;

  const AppointmentDetailsScreen({
    super.key,
    required this.appointment,
    required this.isDoctor,
  });

  @override
  State<AppointmentDetailsScreen> createState() =>
      _AppointmentDetailsScreenState();
}

class _AppointmentDetailsScreenState extends State<AppointmentDetailsScreen> {
  static const _teal = Color(0xFF078A9A);
  static const _navy = Color(0xFF10233F);
  final AppointmentsService _service = AppointmentsService();
  late Map<String, dynamic> _appointment;
  bool _busy = false;
  String? _accessRequestStatus;

  @override
  void initState() {
    super.initState();
    _appointment = Map<String, dynamic>.from(widget.appointment);
    if (!widget.isDoctor) _loadAccessStatus();
  }

  String get _id => (_appointment['id'] ?? '').toString();
  String get _status => (_appointment['status'] ?? '').toString();

  Color get _statusColor => switch (_status) {
        'accepted' => const Color(0xFF078A65),
        'pending' => const Color(0xFFD97706),
        'rejected' || 'cancelled' => const Color(0xFFDC4C4C),
        'completed' => const Color(0xFF2875C7),
        'reschedule_proposed' => const Color(0xFF7654C8),
        _ => const Color(0xFF64748B),
      };

  Future<void> _loadAccessStatus() async {
    if (_appointment['historyConsent'] == true || _id.isEmpty) return;
    try {
      final result = await _service.fetchHistoryAccessStatus(_id);
      if (!mounted) return;
      setState(() {
        _accessRequestStatus = result['requestStatus']?.toString();
        _appointment['historyAccessGranted'] =
            result['historyAccessGranted'] == true;
      });
    } catch (_) {
      // Access status remains hidden if the API is temporarily unavailable.
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<dynamic> Function() action,
      {String? success}) async {
    setState(() => _busy = true);
    try {
      final result = await action();
      if (result is Map<String, dynamic> && result['id'] == _id && mounted) {
        setState(() => _appointment = {..._appointment, ...result});
      }
      if (success != null) _showMessage(success);
      await _loadAccessStatus();
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _respondDoctor(String action) async {
    String? reason;
    if (action == 'reject') {
      final controller = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.info_outline_rounded, color: _teal),
          title: const Text('Decline appointment request'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Reason for declining',
              hintText: 'Let the patient know why',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Keep request'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('Decline'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (reason == null) return;
    }

    await _run(
      () => _service.respond(_id, action, rejectionReason: reason),
      success: action == 'accept'
          ? 'Appointment accepted.'
          : 'Appointment request declined.',
    );
  }

  Future<void> _cancel() async {
    final shouldCancel = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.event_busy_rounded, color: Color(0xFFDC4C4C)),
        title: const Text('Cancel appointment?'),
        content: const Text(
          'The appointment will be cancelled and its time slot released.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep appointment'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel appointment'),
          ),
        ],
      ),
    );
    if (shouldCancel == true) {
      await _run(() => _service.cancel(_id), success: 'Appointment cancelled.');
    }
  }

  Future<void> _rescheduleResponse(String action) async {
    await _run(
      () => _service.respondReschedule(_id, action),
      success: action == 'accept'
          ? 'New appointment time accepted.'
          : 'Appointment cancelled.',
    );
  }

  Future<void> _proposeReschedule() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RescheduleAppointmentScreen(
          appointmentId: _id,
          doctorId: _appointment['doctorId'].toString(),
        ),
      ),
    );
    try {
      final rows = await _service.fetchMine();
      final latest = rows.firstWhere((row) => row['id'] == _id,
          orElse: () => _appointment);
      if (mounted) setState(() => _appointment = latest);
    } catch (_) {}
  }

  Future<void> _saveConsultation() async {
    final form = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _ConsultationDialog(),
    );
    if (form == null) return;
    await _run(
      () => _service.saveConsultation(_id, form),
      success: 'Consultation summary saved and patient notified.',
    );
  }

  Future<void> _historyAction() async {
    try {
      if (_appointment['historyConsent'] != true) {
        final result = await _service.requestHistoryAccess(_id);
        if (result['status'] == 'approved') {
          await _showHistory();
          return;
        }
        _showMessage('History access request sent to the patient.');
        return;
      }
      await _showHistory();
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _showHistory() async {
    setState(() => _busy = true);
    try {
      final data = await _service.fetchPatientHistory(_id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _PatientHistoryDialog(data: data),
      );
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _historyConsentResponse(String decision) async {
    await _run(
      () => _service.respondHistoryAccess(_id, decision),
      success: decision == 'allow'
          ? 'History access allowed.'
          : 'History access denied.',
    );
  }

  Future<void> _downloadPdf() async {
    final result =
        Map<String, dynamic>.from(_appointment['consultation'] as Map? ?? {});
    final bytes = await PdfReportService.generateConsultationSummary(
      patientName: (_appointment['patientName'] ?? 'Patient').toString(),
      doctorName: (_appointment['doctorName'] ?? 'Doctor').toString(),
      appointmentDate: (_appointment['appointmentDate'] ?? '').toString(),
      timeSlot: (_appointment['timeSlot'] ?? '').toString(),
      consultation: result,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'CardioCare_Consultation_$_id.pdf',
    );
  }

  Future<void> _addPrescriptionToMeds() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final rows = List<Map<String, dynamic>>.from(
      (_appointment['consultation']?['prescription'] ?? const []) as List,
    );
    if (rows.isEmpty) {
      _showMessage('There are no prescribed medicines to add.');
      return;
    }

    final batch = FirebaseFirestore.instance.batch();
    final collection = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('medications');
    for (var i = 0; i < rows.length; i++) {
      final item = rows[i];
      final name = (item['name'] ?? '').toString();
      if (name.trim().isEmpty) continue;
      final ref = collection.doc('${_id}_$i');
      batch.set(ref, {
        'name': name,
        'dosage': item['dose'] ?? '',
        'type': item['type'] ?? 'Tablet',
        'frequency': item['frequency'] ?? '',
        'time': '08:00 PM',
        'description':
            'Prescribed by Dr. ${_appointment['doctorName'] ?? 'Doctor'}. '
            'Duration: ${item['duration'] ?? 'As directed'}. '
            'Appointment: ${_appointment['appointmentDate'] ?? ''}',
        'status': 'Active',
        'colorIndex': i % 4,
        'sourceAppointmentId': _id,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    _showMessage('Prescription added to My Medications.');
  }

  @override
  Widget build(BuildContext context) {
    final consultation =
        Map<String, dynamic>.from(_appointment['consultation'] as Map? ?? {});
    final displayDate = _status == 'reschedule_proposed'
        ? _appointment['proposedDate']
        : _appointment['appointmentDate'];
    final displayTime = _status == 'reschedule_proposed'
        ? _appointment['proposedTimeSlot']
        : _appointment['timeSlot'];
    final personName = widget.isDoctor
        ? (_appointment['patientName'] ?? 'Patient').toString()
        : 'Dr. ${_appointment['doctorName'] ?? 'Doctor'}';
    final hasHistoryAccess = _appointment['historyConsent'] == true ||
        _appointment['historyAccessGranted'] == true;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Appointment details'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 34),
            children: [
              _AppointmentHero(
                name: personName,
                date: displayDate?.toString() ?? 'Date unavailable',
                time: displayTime?.toString() ?? 'Time unavailable',
                status: _status,
                color: _statusColor,
                subtitle: widget.isDoctor
                    ? 'Patient appointment'
                    : (_appointment['doctorSpecialization'] ?? 'Cardiology')
                        .toString(),
              ),
              const SizedBox(height: 14),
              _InfoSection(
                title: 'Visit information',
                icon: Icons.notes_rounded,
                children: [
                  _InfoLine(
                    icon: Icons.medical_information_outlined,
                    label: 'Reason for visit',
                    value: (_appointment['reason'] ?? 'Not provided').toString(),
                  ),
                  if ((_appointment['symptoms'] ?? '').toString().isNotEmpty)
                    _InfoLine(
                      icon: Icons.monitor_heart_outlined,
                      label: 'Symptoms',
                      value: _appointment['symptoms'].toString(),
                    ),
                  if (_appointment['attachedPredictionId'] != null)
                    const _InfoLine(
                      icon: Icons.attach_file_rounded,
                      label: 'Prediction',
                      value: 'A risk prediction is attached to this visit.',
                    ),
                  if (_status == 'rejected')
                    _InfoLine(
                      icon: Icons.info_outline_rounded,
                      label: 'Doctor’s note',
                      value: (_appointment['rejectionReason'] ?? '').toString(),
                    ),
                  if (_status == 'reschedule_proposed')
                    _InfoLine(
                      icon: Icons.event_repeat_rounded,
                      label: 'Doctor’s message',
                      value: (_appointment['rescheduleMessage'] ??
                              'A new appointment time was proposed.')
                          .toString(),
                    ),
                  _InfoLine(
                    icon: Icons.privacy_tip_outlined,
                    label: 'Health history',
                    value: hasHistoryAccess
                        ? 'Patient has allowed sharing for this appointment.'
                        : 'Not shared. Access requires the patient’s approval.',
                  ),
                ],
              ),
              if (widget.isDoctor && _status == 'pending') ...[
                const SizedBox(height: 14),
                _ActionSection(
                  title: 'Respond to request',
                  description:
                      'Accept this time or let the patient know you cannot attend.',
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _respondDoctor('reject'),
                      icon: const Icon(Icons.close_rounded),
                      label: const Text('Decline'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB54747),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _busy ? null : () => _respondDoctor('accept'),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Accept request'),
                      style: FilledButton.styleFrom(backgroundColor: _teal),
                    ),
                  ],
                ),
              ],
              if (widget.isDoctor && _status == 'accepted') ...[
                const SizedBox(height: 14),
                _ActionSection(
                  title: 'Manage this visit',
                  description: 'Update the time or add the consultation result.',
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _proposeReschedule,
                      icon: const Icon(Icons.event_repeat_rounded),
                      label: const Text('Propose new time'),
                    ),
                    FilledButton.icon(
                      onPressed: _busy ? null : _saveConsultation,
                      icon: const Icon(Icons.note_alt_rounded),
                      label: const Text('Complete visit'),
                      style: FilledButton.styleFrom(backgroundColor: _teal),
                    ),
                  ],
                ),
              ],
              if (!widget.isDoctor &&
                  (_status == 'pending' || _status == 'accepted')) ...[
                const SizedBox(height: 14),
                _ActionSection(
                  title: 'Need to change your plans?',
                  description: 'You can cancel while the appointment is active.',
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _cancel,
                      icon: const Icon(Icons.event_busy_rounded),
                      label: const Text('Cancel appointment'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB54747),
                      ),
                    ),
                  ],
                ),
              ],
              if (!widget.isDoctor && _status == 'reschedule_proposed') ...[
                const SizedBox(height: 14),
                _ActionSection(
                  title: 'Your doctor proposed a new time',
                  description: '$displayDate at $displayTime',
                  children: [
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _rescheduleResponse('cancel'),
                      child: const Text('Cancel appointment'),
                    ),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _rescheduleResponse('accept'),
                      style: FilledButton.styleFrom(backgroundColor: _teal),
                      child: const Text('Accept new time'),
                    ),
                  ],
                ),
              ],
              if (!widget.isDoctor &&
                  _accessRequestStatus == 'pending' &&
                  _appointment['historyConsent'] != true) ...[
                const SizedBox(height: 14),
                _ConsentCard(
                  onAllow: _busy
                      ? null
                      : () => _historyConsentResponse('allow'),
                  onDeny: _busy
                      ? null
                      : () => _historyConsentResponse('deny'),
                ),
              ],
              if (!widget.isDoctor && _accessRequestStatus == 'denied') ...[
                const SizedBox(height: 14),
                const _NoticeCard(
                  icon: Icons.lock_outline_rounded,
                  title: 'History access denied',
                  message:
                      'Your health records have not been shared with the doctor.',
                ),
              ],
              if (widget.isDoctor &&
                  (_status == 'accepted' || _status == 'completed')) ...[
                const SizedBox(height: 14),
                _ActionSection(
                  title: 'Patient health history',
                  description: hasHistoryAccess
                      ? 'Read-only history is available with patient consent.'
                      : 'Ask the patient for permission before viewing their records.',
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _busy ? null : _historyAction,
                      icon: Icon(hasHistoryAccess
                          ? Icons.health_and_safety_rounded
                          : Icons.lock_open_rounded),
                      label: Text(hasHistoryAccess
                          ? 'View patient history'
                          : 'Request history access'),
                    ),
                  ],
                ),
              ],
              if (!widget.isDoctor && _status == 'completed') ...[
                const SizedBox(height: 14),
                _ConsultationResult(
                  consultation: consultation,
                  onDownload: _downloadPdf,
                  onAddMedicines: _addPrescriptionToMeds,
                ),
              ],
            ],
          ),
          if (_busy)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x330F172A),
                child: Center(
                  child: CircularProgressIndicator(color: _teal),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AppointmentHero extends StatelessWidget {
  const _AppointmentHero({
    required this.name,
    required this.subtitle,
    required this.date,
    required this.time,
    required this.status,
    required this.color,
  });

  final String name;
  final String subtitle;
  final String date;
  final String time;
  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0E7490), Color(0xFF075985)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                child: Icon(
                  name.startsWith('Dr.')
                      ? Icons.medical_services_rounded
                      : Icons.person_rounded,
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  status.replaceAll('_', ' ').toUpperCase(),
                  style: TextStyle(
                    color: color,
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_month_rounded,
                    color: Colors.white, size: 17),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    date,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.schedule_rounded,
                    color: Colors.white, size: 17),
                const SizedBox(width: 6),
                Text(
                  time,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7EDF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(icon: icon, title: title),
          const SizedBox(height: 7),
          ...children,
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 31,
            height: 31,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF5F6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: const Color(0xFF078A9A), size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.blueGrey.shade500,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    color: Color(0xFF243B53),
                    fontSize: 12,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionSection extends StatelessWidget {
  const _ActionSection({
    required this.title,
    required this.description,
    required this.children,
  });

  final String title;
  final String description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7EDF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF10233F),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: TextStyle(
              color: Colors.blueGrey.shade600,
              fontSize: 11,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 9, runSpacing: 8, children: children),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF078A9A), size: 19),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF10233F),
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _ConsentCard extends StatelessWidget {
  const _ConsentCard({
    required this.onAllow,
    required this.onDeny,
  });

  final VoidCallback? onAllow;
  final VoidCallback? onDeny;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9EC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF5DFB6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shield_outlined, color: Color(0xFFB7791F), size: 19),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'History access request',
                  style: TextStyle(
                    color: Color(0xFF6F4A14),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Your doctor is asking to view your health history for this appointment. You can allow or deny access.',
            style: TextStyle(
              color: Color(0xFF755D38),
              fontSize: 11,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onDeny,
                  child: const Text('Deny'),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: FilledButton(
                  onPressed: onAllow,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF078A9A),
                  ),
                  child: const Text('Allow access'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F5F8),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF718096)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(message, style: const TextStyle(fontSize: 11, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConsultationResult extends StatelessWidget {
  const _ConsultationResult({
    required this.consultation,
    required this.onDownload,
    required this.onAddMedicines,
  });

  final Map<String, dynamic> consultation;
  final VoidCallback onDownload;
  final VoidCallback onAddMedicines;

  @override
  Widget build(BuildContext context) {
    final prescription = consultation['prescription'] as List? ?? [];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7EDF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle(
            icon: Icons.assignment_turned_in_rounded,
            title: 'Consultation summary',
          ),
          const SizedBox(height: 13),
          _ResultText(label: 'Diagnosis', value: consultation['diagnosis']),
          _ResultText(label: 'Doctor notes', value: consultation['notes']),
          _ResultList(
            label: 'Lifestyle suggestions',
            values: consultation['lifestyleSuggestions'],
          ),
          _ResultList(
            label: 'Recommended tests',
            values: consultation['recommendedTests'],
          ),
          _ResultList(label: 'Prescription', values: prescription),
          if (consultation['followUpDate'] != null)
            _ResultText(
              label: 'Follow-up date',
              value: consultation['followUpDate'],
            ),
          const SizedBox(height: 13),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onDownload,
                icon: const Icon(Icons.picture_as_pdf_rounded),
                label: const Text('Download PDF'),
              ),
              if (prescription.isNotEmpty)
                FilledButton.tonalIcon(
                  onPressed: onAddMedicines,
                  icon: const Icon(Icons.medication_rounded),
                  label: const Text('Add medicines'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ResultText extends StatelessWidget {
  const _ResultText({required this.label, required this.value});
  final String label;
  final dynamic value;

  @override
  Widget build(BuildContext context) {
    if (value == null || value.toString().trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  color: Color(0xFF718096),
                  fontSize: 10,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(value.toString(),
              style: const TextStyle(
                  color: Color(0xFF243B53), fontSize: 12, height: 1.4)),
        ],
      ),
    );
  }
}

class _ResultList extends StatelessWidget {
  const _ResultList({required this.label, required this.values});
  final String label;
  final dynamic values;

  @override
  Widget build(BuildContext context) {
    if (values is! List || values.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  color: Color(0xFF718096),
                  fontSize: 10,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          ...values.map<Widget>((value) {
            final text = value is Map
                ? '${value['name'] ?? ''} — ${value['dose'] ?? ''}, '
                    '${value['frequency'] ?? ''}, ${value['duration'] ?? ''}'
                : value.toString();
            return Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  ',
                      style: TextStyle(color: Color(0xFF078A9A))),
                  Expanded(
                    child: Text(text,
                        style: const TextStyle(
                            color: Color(0xFF243B53),
                            fontSize: 12,
                            height: 1.35)),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _ConsultationDialog extends StatefulWidget {
  const _ConsultationDialog();

  @override
  State<_ConsultationDialog> createState() => _ConsultationDialogState();
}

class _ConsultationDialogState extends State<_ConsultationDialog> {
  final _formKey = GlobalKey<FormState>();
  final diagnosis = TextEditingController();
  final notes = TextEditingController();
  final lifestyle = TextEditingController();
  final prescription = TextEditingController();
  final tests = TextEditingController();
  final followUp = TextEditingController();

  @override
  void dispose() {
    diagnosis.dispose();
    notes.dispose();
    lifestyle.dispose();
    prescription.dispose();
    tests.dispose();
    followUp.dispose();
    super.dispose();
  }

  List<String> _lines(String value) => value
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  InputDecoration _decoration(String label, IconData icon, {String? hint}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 19),
        filled: true,
        fillColor: const Color(0xFFF7F9FB),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 6),
      contentPadding: const EdgeInsets.fromLTRB(22, 10, 22, 4),
      title: const Row(
        children: [
          CircleAvatar(
            backgroundColor: Color(0xFFE6F5F5),
            child: Icon(Icons.note_alt_rounded, color: Color(0xFF078A9A)),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text('Consultation summary',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: diagnosis,
                  decoration: _decoration('Diagnosis *', Icons.health_and_safety),
                  minLines: 1,
                  maxLines: 2,
                  validator: (value) => (value == null || value.trim().length < 2)
                      ? 'Enter the diagnosis.'
                      : null,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notes,
                  decoration: _decoration('Doctor notes', Icons.notes_rounded),
                  minLines: 2,
                  maxLines: 4,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: lifestyle,
                  decoration: _decoration(
                    'Lifestyle suggestions',
                    Icons.directions_walk_rounded,
                    hint: 'One suggestion per line',
                  ),
                  minLines: 2,
                  maxLines: 4,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: prescription,
                  decoration: _decoration(
                    'Prescription',
                    Icons.medication_rounded,
                    hint: 'Name | dose | frequency | duration (one per line)',
                  ),
                  minLines: 2,
                  maxLines: 5,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tests,
                  decoration: _decoration(
                    'Recommended tests',
                    Icons.biotech_rounded,
                    hint: 'One test per line',
                  ),
                  minLines: 1,
                  maxLines: 3,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: followUp,
                  decoration: _decoration(
                    'Follow-up date',
                    Icons.event_repeat_rounded,
                    hint: 'YYYY-MM-DD (optional)',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final medicines = _lines(prescription.text).map((line) {
              final parts = line.split('|').map((part) => part.trim()).toList();
              return {
                'name': parts.isNotEmpty ? parts[0] : '',
                'dose': parts.length > 1 ? parts[1] : '',
                'frequency': parts.length > 2 ? parts[2] : '',
                'duration': parts.length > 3 ? parts[3] : '',
              };
            }).where((medicine) => medicine['name']!.isNotEmpty).toList();

            Navigator.pop(context, {
              'diagnosis': diagnosis.text.trim(),
              'notes': notes.text.trim(),
              'lifestyle_suggestions': _lines(lifestyle.text),
              'prescription': medicines,
              'recommended_tests': _lines(tests.text),
              'follow_up_date': followUp.text.trim().isEmpty
                  ? null
                  : followUp.text.trim(),
            });
          },
          icon: const Icon(Icons.check_rounded),
          label: const Text('Save result'),
          style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF078A9A)),
        ),
      ],
    );
  }
}

class _PatientHistoryDialog extends StatelessWidget {
  const _PatientHistoryDialog({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final patient = Map<String, dynamic>.from(data['patient'] as Map? ?? {});
    final vitals =
        Map<String, dynamic>.from(data['latestVitals'] as Map? ?? {});
    final predictions =
        List<Map<String, dynamic>>.from(data['predictions'] as List? ?? []);
    final medications =
        List<Map<String, dynamic>>.from(data['medications'] as List? ?? []);

    return AlertDialog(
      title: const Row(
        children: [
          CircleAvatar(
            backgroundColor: Color(0xFFE6F5F5),
            child: Icon(Icons.health_and_safety_rounded,
                color: Color(0xFF078A9A)),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text('Patient health history',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF5F6),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(
                  'Age: ${patient['age'] ?? '—'}   •   Gender: ${patient['gender'] ?? '—'}',
                  style: const TextStyle(
                    color: Color(0xFF125A65),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _HistorySection(
                title: 'Latest vitals',
                rows: vitals.entries
                    .map((entry) => '${_pretty(entry.key)}: ${entry.value ?? '—'}')
                    .toList(),
              ),
              _HistorySection(
                title: 'Prediction history and risk trend',
                rows: predictions
                    .map((prediction) =>
                        '${prediction['createdAt'] ?? ''}  •  ${prediction['riskBand'] ?? '—'}  (${prediction['cvdProbability'] ?? '—'})')
                    .toList(),
              ),
              _HistorySection(
                title: 'Medications',
                rows: medications
                    .map((medicine) =>
                        '${medicine['name'] ?? 'Medicine'} — ${medicine['dosage'] ?? ''}; ${medicine['frequency'] ?? ''}')
                    .toList(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  static String _pretty(String value) => value
      .replaceAllMapped(RegExp(r'([A-Z])'), (match) => ' ${match[1]}')
      .replaceAll('_', ' ')
      .trim();
}

class _HistorySection extends StatelessWidget {
  const _HistorySection({required this.title, required this.rows});
  final String title;
  final List<String> rows;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  color: Color(0xFF10233F), fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          if (rows.isEmpty)
            Text('No records',
                style: TextStyle(color: Colors.blueGrey.shade500, fontSize: 12)),
          ...rows.map((row) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('•  $row',
                    style: const TextStyle(fontSize: 12, height: 1.4)),
              )),
        ],
      ),
    );
  }
}
