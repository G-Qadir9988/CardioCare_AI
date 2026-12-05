import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'appointments/appointment_details_screen.dart';
import 'services/appointments_service.dart';

class DoctorHomeScreen extends StatefulWidget {
  const DoctorHomeScreen({super.key});

  @override
  State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends State<DoctorHomeScreen> {
  static const _navy = Color(0xFF10233F);
  static const _teal = Color(0xFF078A9A);
  final AppointmentsService _service = AppointmentsService();
  late Future<List<Map<String, dynamic>>> _appointmentsFuture;

  @override
  void initState() {
    super.initState();
    _appointmentsFuture = _service.fetchMine();
  }

  Future<void> _refresh() async {
    final request = _service.fetchMine();
    setState(() => _appointmentsFuture = request);
    await request;
  }

  DateTime? _parseDay(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  List<Map<String, dynamic>> _filterAppointments(
    List<Map<String, dynamic>> appointments,
    int tab,
  ) {
    final today = _dateOnly(DateTime.now());
    final filtered = appointments.where((appointment) {
      final status = (appointment['status'] ?? '').toString();
      final dateValue = status == 'reschedule_proposed'
          ? appointment['proposedDate']
          : appointment['appointmentDate'];
      final parsedDate = _parseDay(dateValue);
      final day = parsedDate == null ? null : _dateOnly(parsedDate);

      switch (tab) {
        case 0:
          return status == 'pending' || status == 'reschedule_proposed';
        case 1:
          return status == 'accepted' && day == today;
        case 2:
          return (status == 'accepted' || status == 'reschedule_proposed') &&
              day != null &&
              day.isAfter(today);
        default:
          return status == 'completed' ||
              status == 'rejected' ||
              status == 'cancelled' ||
              (day != null && day.isBefore(today));
      }
    }).toList();

    filtered.sort((a, b) {
      final aDate = _appointmentDate(a);
      final bDate = _appointmentDate(b);
      return aDate.compareTo(bDate);
    });
    if (tab == 3) return filtered.reversed.toList();
    return filtered;
  }

  String _appointmentDate(Map<String, dynamic> appointment) {
    final status = appointment['status'];
    final date = status == 'reschedule_proposed'
        ? appointment['proposedDate']
        : appointment['appointmentDate'];
    final time = status == 'reschedule_proposed'
        ? appointment['proposedTimeSlot']
        : appointment['timeSlot'];
    return '${date ?? ''} ${time ?? ''}';
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/role_select',
      (route) => false,
    );
  }

  int _countForTab(List<Map<String, dynamic>> rows, int tab) =>
      _filterAppointments(rows, tab).length;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          titleSpacing: 20,
          title: const Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: Color(0xFFE5F4F5),
                child: Icon(Icons.medical_services_rounded,
                    color: _teal, size: 19),
              ),
              SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Doctor Portal',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'CARDIOCARE AI',
                    style: TextStyle(
                      color: Color(0xFF7890A5),
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh appointments',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
            IconButton(
              tooltip: 'Sign out',
              onPressed: _signOut,
              icon: const Icon(Icons.logout_rounded),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _appointmentsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: _teal),
              );
            }

            if (snapshot.hasError) {
              return _ErrorState(
                message: snapshot.error
                    .toString()
                    .replaceFirst('Exception: ', ''),
                onRetry: _refresh,
              );
            }

            final appointments = snapshot.data ?? [];
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  child: Column(
                    children: [
                      const _WelcomeCard(),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryCard(
                              label: 'Pending',
                              value: _countForTab(appointments, 0),
                              icon: Icons.inbox_rounded,
                              color: const Color(0xFFD97706),
                              background: const Color(0xFFFFF6E8),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: _SummaryCard(
                              label: 'Today',
                              value: _countForTab(appointments, 1),
                              icon: Icons.today_rounded,
                              color: _teal,
                              background: const Color(0xFFE8F7F7),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: _SummaryCard(
                              label: 'Upcoming',
                              value: _countForTab(appointments, 2),
                              icon: Icons.event_available_rounded,
                              color: const Color(0xFF5B5BD6),
                              background: const Color(0xFFF0EFFF),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 17),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE8EEF4)),
                        ),
                        child: TabBar(
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          labelColor: _teal,
                          unselectedLabelColor: const Color(0xFF718096),
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                          unselectedLabelStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                          indicator: BoxDecoration(
                            color: const Color(0xFFE8F7F7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          dividerColor: Colors.transparent,
                          padding: const EdgeInsets.all(5),
                          tabs: [
                            _tab('Requests', _countForTab(appointments, 0)),
                            _tab('Today', _countForTab(appointments, 1)),
                            _tab('Upcoming', _countForTab(appointments, 2)),
                            _tab('Past', _countForTab(appointments, 3)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: TabBarView(
                    children: List.generate(4, (tab) {
                      final rows = _filterAppointments(appointments, tab);
                      if (rows.isEmpty) {
                        return _EmptyState(tab: tab);
                      }
                      return RefreshIndicator(
                        color: _teal,
                        onRefresh: _refresh,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                          itemCount: rows.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 11),
                          itemBuilder: (context, index) => _AppointmentCard(
                            appointment: rows[index],
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AppointmentDetailsScreen(
                                    appointment: rows[index],
                                    isDoctor: true,
                                  ),
                                ),
                              ).then((_) => _refresh());
                            },
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Tab _tab(String label, int count) {
    return Tab(
      height: 38,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFE7EDF3),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0E7490), Color(0xFF075985)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x250E7490),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Good day, Doctor',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Your patient schedule, all in one place.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.favorite_rounded,
                          color: Color(0xFFFFD3D3), size: 13),
                      SizedBox(width: 5),
                      Text(
                        'Care with confidence',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.health_and_safety_rounded,
              color: Colors.white,
              size: 32,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE9EEF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              Text(
                '$value',
                style: const TextStyle(
                  color: Color(0xFF10233F),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.blueGrey.shade600,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({required this.appointment, required this.onTap});
  final Map<String, dynamic> appointment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = (appointment['status'] ?? 'pending').toString();
    final color = switch (status) {
      'accepted' => const Color(0xFF078A65),
      'pending' => const Color(0xFFD97706),
      'rejected' || 'cancelled' => const Color(0xFFDC4C4C),
      'completed' => const Color(0xFF2875C7),
      'reschedule_proposed' => const Color(0xFF7654C8),
      _ => const Color(0xFF64748B),
    };
    final proposed = status == 'reschedule_proposed';
    final date = appointment[proposed ? 'proposedDate' : 'appointmentDate'];
    final time = appointment[proposed ? 'proposedTimeSlot' : 'timeSlot'];
    final patientName = (appointment['patientName'] ?? 'Patient').toString();
    final initials = patientName.trim().isEmpty
        ? 'P'
        : patientName.trim()[0].toUpperCase();

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: const Color(0xFFE8EEF4)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x080F172A),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: const Color(0xFFEAF4F8),
                    child: Text(
                      initials,
                      style: const TextStyle(
                        color: Color(0xFF087B8D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          patientName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF10233F),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          proposed ? 'Respond to time proposal' : 'Patient visit',
                          style: TextStyle(
                            color: Colors.blueGrey.shade500,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StatusPill(status: status, color: color),
                ],
              ),
              const SizedBox(height: 13),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F8FB),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_month_rounded,
                        color: Color(0xFF078A9A), size: 16),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '$date  •  $time',
                        style: const TextStyle(
                          color: Color(0xFF31465D),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded,
                        color: Color(0xFF91A1B2), size: 19),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                (appointment['reason'] ?? 'No visit reason provided').toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.blueGrey.shade700,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.color});
  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        status.replaceAll('_', ' ').toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.tab});
  final int tab;

  @override
  Widget build(BuildContext context) {
    final messages = [
      ('No requests yet', 'New patient requests will appear here.',
          Icons.inbox_outlined),
      ('A clear schedule today', 'Accepted appointments for today show here.',
          Icons.event_available_outlined),
      ('Nothing upcoming', 'Your future appointments will appear here.',
          Icons.calendar_month_outlined),
      ('No past visits', 'Completed and closed appointments show here.',
          Icons.history_rounded),
    ];
    final item = messages[tab];

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: Color(0xFFEAF4F7),
                shape: BoxShape.circle,
              ),
              child: Icon(item.$3, color: const Color(0xFF078A9A), size: 32),
            ),
            const SizedBox(height: 16),
            Text(
              item.$1,
              style: const TextStyle(
                color: Color(0xFF10233F),
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              item.$2,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.blueGrey.shade500,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                color: Color(0xFF7890A5), size: 40),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
