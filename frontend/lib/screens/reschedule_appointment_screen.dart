import 'package:flutter/material.dart';

import 'services/appointments_service.dart';

class RescheduleAppointmentScreen extends StatefulWidget {
  final String appointmentId;
  final String doctorId;

  const RescheduleAppointmentScreen({
    super.key,
    required this.appointmentId,
    required this.doctorId,
  });

  @override
  State<RescheduleAppointmentScreen> createState() =>
      _RescheduleAppointmentScreenState();
}

class _RescheduleAppointmentScreenState
    extends State<RescheduleAppointmentScreen> {
  static const _teal = Color(0xFF078A9A);
  final AppointmentsService _service = AppointmentsService();
  DateTime _date = DateTime.now();
  List<Map<String, dynamic>> _slots = [];
  String? _selectedSlot;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSlots();
  }

  String _formatDate(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  String _prettyDate(DateTime day) =>
      '${_weekdays[day.weekday - 1]}, ${day.day} ${_months[day.month - 1]} ${day.year}';

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  Future<void> _loadSlots() async {
    setState(() {
      _loading = true;
      _error = null;
      _selectedSlot = null;
    });
    try {
      final available = await _service.fetchSlots(widget.doctorId, _date);
      if (!mounted) return;
      setState(() {
        _slots = available.where((slot) => slot['available'] == true).toList();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var initial = DateTime(_date.year, _date.month, _date.day);
    if (initial.isBefore(today)) initial = today;
    if (initial.weekday == DateTime.sunday) {
      initial = initial.add(const Duration(days: 1));
    }

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 14)),
      selectableDayPredicate: (day) => day.weekday != DateTime.sunday,
      helpText: 'Choose a clinic date (Mon–Sat)',
    );
    if (selectedDate == null) return;
    setState(() => _date = selectedDate);
    await _loadSlots();
  }

  Future<void> _sendProposal() async {
    final slot = _selectedSlot;
    if (slot == null) return;
    setState(() => _saving = true);
    try {
      await _service.proposeReschedule(
        widget.appointmentId,
        _date,
        slot,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New time proposal sent to the patient.')),
      );
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FC),
      appBar: AppBar(
        title: const Text('Propose a new time'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0E7490), Color(0xFF075985)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(21),
                  ),
                  child: const Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Color(0x33FFFFFF),
                        child: Icon(Icons.event_repeat_rounded,
                            color: Colors.white),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Offer another appointment time',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'The patient will be notified and can accept or cancel.',
                              style: TextStyle(
                                color: Color(0xDFFFFFFF),
                                fontSize: 11,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const _StepHeading(
                  number: '1',
                  title: 'Choose a date',
                  subtitle: 'Clinic hours are Monday to Saturday.',
                ),
                const SizedBox(height: 10),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(17),
                  child: InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(17),
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(color: const Color(0xFFE5EDF3)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F7F7),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(Icons.calendar_month_rounded,
                                color: _teal),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Selected date',
                                  style: TextStyle(
                                    color: Color(0xFF718096),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _prettyDate(_date),
                                  style: const TextStyle(
                                    color: Color(0xFF10233F),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded,
                              color: Color(0xFF8295A8)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const _StepHeading(
                  number: '2',
                  title: 'Select an available slot',
                  subtitle: 'Each appointment is 30 minutes.',
                ),
                const SizedBox(height: 12),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: CircularProgressIndicator(color: _teal),
                    ),
                  )
                else if (_error != null)
                  _FeedbackCard(
                    icon: Icons.cloud_off_rounded,
                    message: _error!,
                    actionLabel: 'Retry',
                    onAction: _loadSlots,
                  )
                else if (_slots.isEmpty)
                  const _FeedbackCard(
                    icon: Icons.event_busy_rounded,
                    message:
                        'No time slots are available on this date. Please choose another day.',
                  )
                else
                  Wrap(
                    spacing: 9,
                    runSpacing: 9,
                    children: _slots.map((slot) {
                      final time = slot['time'].toString();
                      final selected = time == _selectedSlot;
                      return ChoiceChip(
                        avatar: Icon(
                          selected ? Icons.check_circle : Icons.schedule,
                          size: 16,
                          color: selected ? Colors.white : _teal,
                        ),
                        label: Text(time),
                        selected: selected,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _selectedSlot = time),
                        selectedColor: _teal,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: selected
                              ? _teal
                              : const Color(0xFFE0E8EF),
                        ),
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : const Color(0xFF243B53),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE8EEF4))),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: _saving || _selectedSlot == null || _loading
                      ? null
                      : _sendProposal,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded),
                  label: Text(_saving ? 'Sending proposal…' : 'Send new time'),
                  style: FilledButton.styleFrom(backgroundColor: _teal),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepHeading extends StatelessWidget {
  const _StepHeading({
    required this.number,
    required this.title,
    required this.subtitle,
  });

  final String number;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 27,
          height: 27,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Color(0xFFE8F7F7),
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Color(0xFF078A9A),
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      color: Color(0xFF10233F),
                      fontSize: 14,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: TextStyle(
                      color: Colors.blueGrey.shade500, fontSize: 10)),
            ],
          ),
        ),
      ],
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5EDF3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: const Color(0xFF7890A5), size: 27),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF52677D),
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
