import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'services/alerts_service.dart';
import 'services/appointments_service.dart';
import 'services/recommendation_service.dart';
import 'widgets/bottom_fade_scroll.dart';

/// A single item shown in the notification list. Built from one of three
/// real sources in the app -- see [_NotificationsScreenState._loadAll]:
///
/// 1. "alert"      -> backend /alerts (auto-created on a HIGH cvd_probability
///                    result from /predict). Marking as read calls the
///                    backend's PATCH /alerts/{id}/acknowledge.
/// 2. "medication" -> Firestore users/{uid}/medications. A medication doc
///                    only exists while it's still pending (Medications
///                    screen deletes it once marked Taken/Skipped), so any
///                    doc found here IS an active reminder.
/// 3. "routine"    -> derived from GET /recommendations (checkup_frequency +
///                    risk band from the user's latest prediction), or a
///                    "get started" nudge if they have no prediction yet.
class _NotificationItem {
  final String id;
  final String source; // 'alert' | 'medication' | 'routine'
  final String title;
  final String subtitle;
  final String time;
  final String tag;
  final String category; // 'critical' | 'meds' | 'schedule'
  final IconData icon;
  final Color accentColor;
  final Color bgColor;
  final String? actionLabel;
  final String? actionRoute;
  bool isUnread;

  _NotificationItem({
    required this.id,
    required this.source,
    required this.title,
    required this.subtitle,
    required this.time,
    required this.tag,
    required this.category,
    required this.icon,
    required this.accentColor,
    required this.bgColor,
    required this.isUnread,
    this.actionLabel,
    this.actionRoute,
  });
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final AlertsService _alertsService = AlertsService();
  final RecommendationService _recommendationService = RecommendationService();
  final AppointmentsService _appointmentsService = AppointmentsService();

  int _selectedFilter = 0; // 0: All, 1: Critical, 2: Meds, 3: Routine
  bool _isLoading = true;
  bool _hadLoadError = false;

  // Meds/routine reminders have no backend "read" flag -- track locally
  // for this session so the UI can still respond to a tap.
  final Set<String> _locallyReadIds = {};

  // Meds/routine items have no backend "delete" either -- track dismissed
  // ones locally so they stay hidden for the rest of this session even
  // after a pull-to-refresh (alerts are actually deleted on the backend,
  // see _dismissNotification below, so they don't need this).
  final Set<String> _locallyDismissedIds = {};

  List<_NotificationItem> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _callEmergency1122() async {
    final Uri launchUri = Uri(scheme: 'tel', path: '1122');
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    }
  }

  String _formatIsoTime(String? iso) {
    if (iso == null) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final local = dt.toLocal();
    final now = DateTime.now();
    final isToday = local.year == now.year && local.month == now.month && local.day == now.day;
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final ampm = local.hour >= 12 ? 'PM' : 'AM';
    final timePart = '$hour12:$minute $ampm';
    if (isToday) return 'Today, $timePart';
    return '${local.day}/${local.month}/${local.year}, $timePart';
  }

  // ---------------------------------------------------------------------
  // 1. Backend alerts (Module 6.5) -- auto-created on High CVD risk
  // ---------------------------------------------------------------------
  Future<List<_NotificationItem>> _loadAlerts() async {
    final alerts = await _alertsService.fetchAlerts();
    return alerts.map((a) {
      final acknowledged = a['acknowledged'] == true;
      final prob = (a['cvd_probability'] as num?)?.toDouble();
      return _NotificationItem(
        id: (a['id'] ?? '').toString(),
        source: 'alert',
        title: 'High Cardiovascular Risk Detected',
        subtitle: (a['message'] as String?) ??
            (prob != null
                ? 'High cardiovascular risk detected (probability: ${(prob * 100).round()}%).'
                : 'A recent prediction flagged high cardiovascular risk.'),
        time: _formatIsoTime(a['created_at'] as String?),
        tag: 'CRITICAL',
        category: 'critical',
        icon: Icons.warning_amber_rounded,
        accentColor: const Color(0xFFEF4444),
        bgColor: const Color(0xFFFEF2F2),
        isUnread: !acknowledged,
        actionLabel: 'View History',
        actionRoute: '/history',
      );
    }).toList();
  }

  Future<List<_NotificationItem>> _loadAppointmentUpdates() async {
    final rows = await _appointmentsService.fetchNotifications();
    final user = FirebaseAuth.instance.currentUser;
    var isDoctor = false;
    if (user != null) {
      final profile = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      isDoctor = (profile.data()?['role'] ?? 'patient') == 'doctor';
    }
    return rows.map((row) {
      final type = (row['type'] ?? '').toString();
      final patientAction = type == 'history_access_requested';
      return _NotificationItem(
        id: (row['id'] ?? '').toString(),
        source: 'appointment',
        title: (row['title'] ?? 'Appointment update').toString(),
        subtitle: (row['body'] ?? '').toString(),
        time: _formatIsoTime(row['createdAt']?.toString()),
        tag: patientAction ? 'CONSENT' : 'APPOINTMENT',
        category: 'schedule',
        icon: patientAction ? Icons.privacy_tip_outlined : Icons.event_available_outlined,
        accentColor: const Color(0xFF0E7490),
        bgColor: const Color(0xFFE6FFFB),
        isUnread: row['read'] != true,
        actionLabel: 'Open appointments',
        actionRoute: isDoctor ? '/doctor_home' : '/my_appointments',
      );
    }).toList();
  }

  // ---------------------------------------------------------------------
  // 2. Pending medications (Firestore) -- exists = not yet taken/skipped
  // ---------------------------------------------------------------------
  Future<List<_NotificationItem>> _loadMedicationReminders() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];

    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('medications')
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      final name = (data['name'] as String?) ?? 'Medication';
      final dosage = (data['dosage'] as String?) ?? '';
      final frequency = (data['frequency'] as String?) ?? '';
      final time = (data['time'] as String?) ?? '';
      final localId = 'med_${doc.id}';

      return _NotificationItem(
        id: doc.id,
        source: 'medication',
        title: 'Time for Medication: $name',
        subtitle: [
          if (dosage.isNotEmpty) dosage,
          if (frequency.isNotEmpty) frequency,
        ].join(' • '),
        time: time.isNotEmpty ? 'Today, $time' : 'Today',
        tag: 'MEDICATION',
        category: 'meds',
        icon: Icons.medication_liquid_rounded,
        accentColor: const Color(0xFF10B981),
        bgColor: const Color(0xFFECFDF5),
        isUnread: !_locallyReadIds.contains(localId),
        actionLabel: 'Open Medications',
        actionRoute: '/medications',
      );
    }).toList();
  }

  // ---------------------------------------------------------------------
  // 3. Routine check-up reminder -- derived from /recommendations
  //    (checkup_frequency + risk band from the user's latest prediction)
  // ---------------------------------------------------------------------
  Future<List<_NotificationItem>> _loadRoutineReminder() async {
    const localId = 'routine_checkup';
    const startId = 'routine_get_started';

    try {
      final result = await _recommendationService.fetchLatestRecommendations();
      final riskBand = (result['risk_band'] as String?) ?? 'Moderate';
      final checkupFrequency = (result['checkup_frequency'] as String?) ?? '';
      final summary = (result['summary'] as String?) ?? '';

      final isUrgent = riskBand == 'High';
      final isLow = riskBand == 'Low';

      return [
        _NotificationItem(
          id: localId,
          source: 'routine',
          title: isUrgent ? 'Medical Check-up Recommended' : 'Check-up Reminder',
          subtitle: '$summary Recommended check-up frequency: $checkupFrequency.',
          time: 'Based on your latest assessment',
          tag: isUrgent ? 'URGENT' : 'CHECK-UP',
          category: 'schedule',
          icon: Icons.calendar_month_rounded,
          accentColor: isUrgent ? const Color(0xFFEF4444) : const Color(0xFF0284C7),
          bgColor: isUrgent ? const Color(0xFFFEF2F2) : const Color(0xFFF0F9FF),
          isUnread: !isLow && !_locallyReadIds.contains(localId),
          actionLabel: 'View Recommendations',
          actionRoute: '/recommendations',
        ),
      ];
    } catch (e) {
      // No prediction saved yet -> nudge the user to run their first one,
      // instead of silently showing nothing.
      if (e.toString().contains('No prediction history')) {
        return [
          _NotificationItem(
            id: startId,
            source: 'routine',
            title: 'Complete Your First Risk Assessment',
            subtitle:
                'Add your health data and run a prediction to start receiving personalized alerts and check-up reminders.',
            time: 'Get started',
            tag: 'GET STARTED',
            category: 'schedule',
            icon: Icons.assignment_turned_in_rounded,
            accentColor: const Color(0xFF0284C7),
            bgColor: const Color(0xFFF0F9FF),
            isUnread: !_locallyReadIds.contains(startId),
            actionLabel: 'Add Health Data',
            actionRoute: '/add_health_data',
          ),
        ];
      }
      // Any other backend hiccup: don't block the rest of the screen.
      return [];
    }
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _hadLoadError = false;
    });

    List<_NotificationItem> alerts = [];
    List<_NotificationItem> meds = [];
    List<_NotificationItem> routine = [];
    List<_NotificationItem> appointmentUpdates = [];
    bool alertsFailed = false;

    try {
      alerts = await _loadAlerts();
    } catch (e) {
      alertsFailed = true;
      debugPrint('Failed to load alerts: $e');
    }

    try {
      appointmentUpdates = await _loadAppointmentUpdates();
    } catch (e) {
      debugPrint('Failed to load appointment notifications: $e');
    }

    try {
      meds = await _loadMedicationReminders();
    } catch (e) {
      debugPrint('Failed to load medication reminders: $e');
    }

    try {
      routine = await _loadRoutineReminder();
    } catch (e) {
      debugPrint('Failed to load routine reminder: $e');
    }

    // Newest alerts first, then meds, then the routine card at the bottom.
    // Filter out anything dismissed earlier this session (meds/routine have
    // no backend delete, so this is how we keep them hidden after refresh).
    final combined = [...alerts, ...appointmentUpdates, ...meds, ...routine]
        .where((n) => !_locallyDismissedIds.contains(_dismissKey(n)))
        .toList();

    if (!mounted) return;
    setState(() {
      _notifications = combined;
      _isLoading = false;
      _hadLoadError = alertsFailed && appointmentUpdates.isEmpty && meds.isEmpty && routine.isEmpty;
    });
  }

  List<_NotificationItem> get _filteredList {
    if (_selectedFilter == 1) {
      return _notifications.where((n) => n.category == 'critical').toList();
    } else if (_selectedFilter == 2) {
      return _notifications.where((n) => n.category == 'meds').toList();
    } else if (_selectedFilter == 3) {
      return _notifications.where((n) => n.category == 'schedule').toList();
    }
    return _notifications;
  }

  Future<void> _markAsRead(_NotificationItem item) async {
    if (!item.isUnread) return;

    setState(() => item.isUnread = false);

    if (item.source == 'alert') {
      try {
        await _alertsService.acknowledgeAlert(item.id);
      } catch (e) {
        // Revert on failure so the UI stays honest about backend state.
        if (mounted) setState(() => item.isUnread = true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't reach the server. Try again.")),
          );
        }
      }
    } else if (item.source == 'appointment') {
      try {
        await _appointmentsService.markNotificationRead(item.id);
      } catch (_) {
        if (mounted) setState(() => item.isUnread = true);
      }
    } else {
      _locallyReadIds.add(item.source == 'medication' ? 'med_${item.id}' : item.id);
    }
  }

  String _dismissKey(_NotificationItem item) =>
      item.source == 'medication' ? 'med_${item.id}' : item.id;

  /// Called by the "Dismiss" button in the notification detail sheet.
  /// Removes the card from the visible list right away. For real backend
  /// alerts it also deletes the alert on the server so it won't come back
  /// on the next refresh; meds/routine items are hidden for this session
  /// only, since they're derived/live data rather than a deletable record.
  Future<void> _dismissNotification(_NotificationItem item) async {
    setState(() {
      _locallyDismissedIds.add(_dismissKey(item));
      _notifications.removeWhere((n) => n.id == item.id && n.source == item.source);
    });

    if (item.source == 'alert') {
      try {
        await _alertsService.dismissAlert(item.id);
      } catch (e) {
        // Backend delete failed -- don't fight the user by bringing the
        // card back; just let them know it may reappear on next refresh.
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Dismissed, but couldn't sync with the server."),
            ),
          );
        }
      }
    }
  }

  Future<void> _markAllAsRead() async {
    final unreadAlerts = _notifications.where((n) => n.source == 'alert' && n.isUnread).toList();
    final unreadAppointments = _notifications.where((n) => n.source == 'appointment' && n.isUnread).toList();

    setState(() {
      for (var n in _notifications) {
        n.isUnread = false;
      }
    });
    for (var n in _notifications.where((n) => n.source != 'alert' && n.source != 'appointment')) {
      _locallyReadIds.add(n.source == 'medication' ? 'med_${n.id}' : n.id);
    }

    for (final n in unreadAlerts) {
      try {
        await _alertsService.acknowledgeAlert(n.id);
      } catch (_) {
        // Best-effort; a failed ack here just means it'll show unread again
        // next time the screen refreshes.
      }
    }
    for (final n in unreadAppointments) {
      try { await _appointmentsService.markNotificationRead(n.id); } catch (_) {}
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("All alerts marked as read"),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  void _showNotificationDetail(_NotificationItem item) {
    _markAsRead(item);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(22.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: item.bgColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(item.icon, color: item.accentColor, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        item.time,
                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 10),
            const Text(
              "Details:",
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 6),
            Text(
              item.subtitle,
              style: TextStyle(fontSize: 13, color: Colors.blueGrey.shade800, height: 1.4),
            ),
            const SizedBox(height: 24),
            if (item.actionLabel != null && item.actionRoute != null) ...[
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pushNamed(context, item.actionRoute!);
                  },
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: item.accentColor),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    item.actionLabel!,
                    style: TextStyle(color: item.accentColor, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _dismissNotification(item);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: const Text(
                  "Dismiss",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F172A);
    const Color surfaceBg = Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            // -------------------------------------------------------------
            // 1. TOP BAR
            // -------------------------------------------------------------
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: primaryNavy, size: 18),
                      tooltip: "Back",
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const Text(
                    'Alerts & Notifications',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: primaryNavy,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.done_all_rounded, color: Color(0xFF0284C7), size: 20),
                      tooltip: "Mark all as read",
                      onPressed: _notifications.any((n) => n.isUnread) ? _markAllAsRead : null,
                    ),
                  ),
                ],
              ),
            ),

            // -------------------------------------------------------------
            // 2. CATEGORY FILTER CHIPS
            // -------------------------------------------------------------
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 6.0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildFilterChip("All Alerts", 0),
                    const SizedBox(width: 8),
                    _buildFilterChip("⚠️ Critical", 1),
                    const SizedBox(width: 8),
                    _buildFilterChip("💊 Meds", 2),
                    const SizedBox(width: 8),
                    _buildFilterChip("📅 Routine", 3),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            // -------------------------------------------------------------
            // 3. NOTIFICATION LIST
            // -------------------------------------------------------------
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadAll,
                color: const Color(0xFF0284C7),
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _filteredList.isEmpty
                        ? _buildEmptyState()
                        : BottomFadeScroll(
            fadeColor: surfaceBg,
            child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
                            itemCount: _filteredList.length,
                            separatorBuilder: (ctx, idx) => const SizedBox(height: 12),
                            itemBuilder: (ctx, idx) => _buildNotificationCard(_filteredList[idx]),
                          ),
          ),
              ),
            ),

            // -------------------------------------------------------------
            // 4. FLOATING EMERGENCY CALL ACTION (1122)
            // -------------------------------------------------------------
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Container(
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00C853), Color(0xFF0091EA)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0091EA).withValues(alpha: 0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(28),
                    onTap: _callEmergency1122,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 22),
                        SizedBox(width: 10),
                        Text(
                          "Emergency Call (1122)",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                        ),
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

  // -------------------------------------------------------------
  // 🧱 HELPER WIDGETS
  // -------------------------------------------------------------

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 60),
      children: [
        Icon(
          _hadLoadError ? Icons.wifi_off_rounded : Icons.notifications_off_rounded,
          size: 52,
          color: Colors.grey.shade300,
        ),
        const SizedBox(height: 16),
        Text(
          _hadLoadError ? "Couldn't load notifications" : "You're all caught up!",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 6),
        Text(
          _hadLoadError
              ? "Make sure the backend is running, then pull down to retry."
              : "No alerts in this category right now.",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, int index) {
    final isSelected = _selectedFilter == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF0F172A) : Colors.grey.shade300,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : Colors.blueGrey.shade700,
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationCard(_NotificationItem item) {
    final Color itemColor = item.accentColor;
    final Color itemBg = item.bgColor;
    final bool isUnread = item.isUnread;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isUnread ? itemColor.withValues(alpha: 0.3) : Colors.grey.shade200,
          width: isUnread ? 1.3 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isUnread ? itemColor.withValues(alpha: 0.07) : Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _showNotificationDetail(item),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: itemBg, borderRadius: BorderRadius.circular(14)),
                  child: Icon(item.icon, color: itemColor, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: itemColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              item.tag,
                              style: TextStyle(
                                color: itemColor,
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          if (isUnread) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(color: itemColor, shape: BoxShape.circle),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.title,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.time,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.blueGrey.shade500,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: Colors.grey.shade50, shape: BoxShape.circle),
                  child: const Icon(Icons.arrow_forward_ios_rounded, size: 13, color: Color(0xFF0284C7)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
