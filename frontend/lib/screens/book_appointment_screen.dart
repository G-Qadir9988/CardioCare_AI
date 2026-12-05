import 'package:flutter/material.dart';
import 'services/appointments_service.dart';

class BookAppointmentScreen extends StatefulWidget {
  final String? attachedPredictionId;
  const BookAppointmentScreen({super.key, this.attachedPredictionId});
  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  final _service = AppointmentsService();
  final _reason = TextEditingController();
  final _symptoms = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _slots = [];
  String? _doctorId;
  String? _selectedSlot;
  DateTime _date = DateTime.now();
  bool _historyConsent = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() { super.initState(); _loadDoctors(); }
  @override
  void dispose() { _reason.dispose(); _symptoms.dispose(); super.dispose(); }

  Future<void> _loadDoctors() async {
    try {
      final doctors = await _service.fetchDoctors();
      if (!mounted) return;
      setState(() { _doctors = doctors; _doctorId = doctors.isEmpty ? null : doctors.first['id'].toString(); _loading = false; });
      if (_doctorId != null) await _loadSlots();
    } catch (e) { if (mounted) setState(() { _loading = false; _error = _clean(e); }); }
  }
  Future<void> _loadSlots() async {
    if (_doctorId == null) return;
    setState(() { _slots = []; _selectedSlot = null; _loading = true; _error = null; });
    try {
      final slots = await _service.fetchSlots(_doctorId!, _date);
      if (mounted) setState(() { _slots = slots; _loading = false; });
    } catch (e) { if (mounted) setState(() { _loading = false; _error = _clean(e); }); }
  }
  String _clean(Object e) => e.toString().replaceFirst('Exception: ', '');
  String _dateLabel(DateTime d) => '${['Mon','Tue','Wed','Thu','Fri','Sat','Sun'][d.weekday-1]}, ${d.day}/${d.month}/${d.year}';
  Future<void> _pickDate() async {
    final now = DateTime.now();
    var initial = DateTime(_date.year, _date.month, _date.day);
    if (initial.isBefore(DateTime(now.year, now.month, now.day))) initial = DateTime(now.year, now.month, now.day);
    if (initial.weekday == DateTime.sunday) initial = initial.add(const Duration(days: 1));
    final picked = await showDatePicker(context: context, initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day), lastDate: now.add(const Duration(days: 14)),
      selectableDayPredicate: (day) => day.weekday >= DateTime.monday && day.weekday <= DateTime.saturday,
      helpText: 'Choose a clinic date (Mon–Sat)');
    if (picked != null) { setState(() => _date = picked); await _loadSlots(); }
  }
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _doctorId == null || _selectedSlot == null) return;
    setState(() => _saving = true);
    try {
      await _service.book(doctorId: _doctorId!, date: _date, time: _selectedSlot!, reason: _reason.text.trim(),
        symptoms: _symptoms.text.trim(), historyConsent: _historyConsent, predictionId: widget.attachedPredictionId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Appointment request sent.')));
      Navigator.pushReplacementNamed(context, '/my_appointments');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_clean(e))));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0F172A); const teal = Color(0xFF0E7490);
    return Scaffold(backgroundColor: Colors.transparent, appBar: AppBar(title: const Text('Book Appointment'), backgroundColor: Colors.white),
      body: _loading && _doctors.isEmpty ? const Center(child: CircularProgressIndicator()) : _doctors.isEmpty
        ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Text(_error ?? 'No doctors are available yet. Please try again later.', textAlign: TextAlign.center)))
        : Form(key: _formKey, child: ListView(padding: const EdgeInsets.all(18), children: [
          const Text('Choose a doctor', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: navy)),
          const SizedBox(height: 10),
          ..._doctors.map((doctor) {
            final chosen = doctor['id'].toString() == _doctorId;
            return Card(color: Colors.white, elevation: chosen ? 2 : 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: chosen ? teal : Colors.grey.shade200, width: chosen ? 1.5 : 1)),
              child: InkWell(borderRadius: BorderRadius.circular(16), onTap: () { setState(() => _doctorId = doctor['id'].toString()); _loadSlots(); },
                child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [CircleAvatar(backgroundColor: teal.withValues(alpha: .1), child: const Icon(Icons.medical_services_rounded, color: teal)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Dr. ${doctor['name']}', style: const TextStyle(fontWeight: FontWeight.w800, color: navy)), Text(doctor['specialization']?.toString() ?? 'Cardiology', style: const TextStyle(color: teal, fontWeight: FontWeight.w600)), const SizedBox(height: 4), Text(doctor['bio']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 12))])), if (chosen) const Icon(Icons.check_circle, color: teal)]))));
          }),
          const SizedBox(height: 22),
          const Text('Select date', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy)),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.calendar_month_outlined), label: Text(_dateLabel(_date)), style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(14), alignment: Alignment.centerLeft)),
          const SizedBox(height: 16),
          const Text('Available time slots', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy)),
          const SizedBox(height: 8),
          if (_loading) const Center(child: Padding(padding: EdgeInsets.all(14), child: CircularProgressIndicator()))
          else if (_slots.where((s) => s['available'] == true).isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('No slots are available on this date. Choose another day.'))
          else Wrap(spacing: 8, runSpacing: 8, children: _slots.where((s) => s['available'] == true).map((slot) {
            final value = slot['time'].toString(); final chosen = value == _selectedSlot;
            return ChoiceChip(label: Text(value), selected: chosen, onSelected: (_) => setState(() => _selectedSlot = value), selectedColor: teal.withValues(alpha: .16), labelStyle: TextStyle(color: chosen ? teal : navy, fontWeight: FontWeight.w700));
          }).toList()),
          const SizedBox(height: 20),
          TextFormField(controller: _reason, decoration: const InputDecoration(labelText: 'Reason for visit', border: OutlineInputBorder(), prefixIcon: Icon(Icons.help_outline)), validator: (v) => (v == null || v.trim().length < 2) ? 'Please enter the reason for your visit.' : null, maxLength: 500),
          const SizedBox(height: 12),
          TextFormField(controller: _symptoms, decoration: const InputDecoration(labelText: 'Symptoms (optional)', border: OutlineInputBorder(), prefixIcon: Icon(Icons.monitor_heart_outlined)), minLines: 2, maxLines: 4, maxLength: 2000),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _historyConsent, activeColor: teal, onChanged: (v) => setState(() => _historyConsent = v), title: const Text('Share my health history with this doctor', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('You can choose not to share. The doctor can request access later.'),),
          if (widget.attachedPredictionId != null) const ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.attach_file, color: teal), title: Text('Latest prediction will be attached'), subtitle: Text('You can review it with the doctor.')),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_error!, style: const TextStyle(color: Colors.red))),
          const SizedBox(height: 8),
          SizedBox(height: 52, child: ElevatedButton.icon(onPressed: _saving || _selectedSlot == null ? null : _submit, icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.event_available), label: const Text('Send Appointment Request'), style: ElevatedButton.styleFrom(backgroundColor: teal, foregroundColor: Colors.white))),
          const SizedBox(height: 20),
        ])));
  }
}

