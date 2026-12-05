import 'package:flutter/material.dart';

import 'package:url_launcher/url_launcher.dart';

import 'package:lottie/lottie.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'workout_timer_screen.dart';
import 'widgets/bottom_fade_scroll.dart';
import 'widgets/horizontal_scroll_indicator.dart';



class CardioExerciseRoutineScreen extends StatefulWidget {

  const CardioExerciseRoutineScreen({super.key});



  @override

  State<CardioExerciseRoutineScreen> createState() => _CardioExerciseRoutineScreenState();

}



class _CardioExerciseRoutineScreenState extends State<CardioExerciseRoutineScreen> {

  // Weekly plan, in day order Mon(0) .. Sun(6). Duration is display-only;

  // "Total" below is the sum of these planned minutes.

  static const List<Map<String, String>> _weeklyPlan = [

    {'day': 'Mon', 'activity': 'Brisk Walk', 'duration': '30m'},

    {'day': 'Tue', 'activity': 'Cycling', 'duration': '25m'},

    {'day': 'Wed', 'activity': 'Brisk Walk', 'duration': '30m'},

    {'day': 'Thu', 'activity': 'Stretching', 'duration': '--'},

    {'day': 'Fri', 'activity': 'Brisk Walk', 'duration': '30m'},

    {'day': 'Sat', 'activity': 'Cycling', 'duration': '35m'},

    {'day': 'Sun', 'activity': 'Rest Day', 'duration': '--'},

  ];

  static const int _weeklyGoalMinutes = 150;



  int _weeklyMinutesDone = 0;

  bool _completedToday = false;

  bool _loadingProgress = true;

  // Controller shared between the horizontal exercise-video carousel and
  // the scroll-position indicator bar rendered just beneath it.
  final ScrollController _videoScrollController = ScrollController();

  @override
  void initState() {

    super.initState();

    _loadWeeklyProgress();

  }

  @override
  void dispose() {
    _videoScrollController.dispose();
    super.dispose();
  }



  // Monday-anchored key for "this week" so totals naturally reset once a

  // new week starts, without needing a background job or cron.

  String _weekKey(DateTime date) {

    final monday = date.subtract(Duration(days: date.weekday - 1));

    return '${monday.year}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';

  }



  String _dateKey(DateTime date) {

    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  }



  Future<void> _loadWeeklyProgress() async {

    final prefs = await SharedPreferences.getInstance();

    final now = DateTime.now();

    final currentWeekKey = _weekKey(now);

    final storedWeekKey = prefs.getString('cardio_week_key');

    final lastWorkoutDate = prefs.getString('cardio_last_workout_date');



    int minutes = 0;

    if (storedWeekKey == currentWeekKey) {

      minutes = prefs.getInt('cardio_week_minutes') ?? 0;

    }



    if (!mounted) return;

    setState(() {

      _weeklyMinutesDone = minutes;

      _completedToday = lastWorkoutDate == _dateKey(now);

      _loadingProgress = false;

    });

  }



  Future<void> _recordWorkoutCompletion(int completedMinutes) async {

    if (completedMinutes <= 0) return;

    final prefs = await SharedPreferences.getInstance();

    final now = DateTime.now();

    final currentWeekKey = _weekKey(now);

    final storedWeekKey = prefs.getString('cardio_week_key');



    // If we've rolled into a new week since the last save, start this

    // week's total fresh instead of carrying last week's minutes forward.

    final baseMinutes = (storedWeekKey == currentWeekKey) ? _weeklyMinutesDone : 0;

    final updatedMinutes = baseMinutes + completedMinutes;



    await prefs.setString('cardio_week_key', currentWeekKey);

    await prefs.setInt('cardio_week_minutes', updatedMinutes);

    await prefs.setString('cardio_last_workout_date', _dateKey(now));



    if (!mounted) return;

    setState(() {

      _weeklyMinutesDone = updatedMinutes;

      _completedToday = true;

    });

  }



  Future<void> _launchYouTubeVideo(String url) async {

    final Uri uri = Uri.parse(url);

    if (await canLaunchUrl(uri)) {

      await launchUrl(uri, mode: LaunchMode.externalApplication);

    }

  }



  @override

  Widget build(BuildContext context) {

    const Color primaryNavy = Color(0xFF0F2042);

    const Color accentTeal = Color(0xFF0D9488);

    const Color surfaceBg = Color(0xFFF8FAFC);



    final List<Map<String, String>> exerciseVideos = [

      {

        'title': '10-Min Low-Impact Cardio',

        'subtitle': 'Joint-friendly heart workout',

        'duration': '12:12',

        'url': 'https://youtu.be/aiB9wQY1GkQ',

        'thumbnail': 'https://img.youtube.com/vi/aiB9wQY1GkQ/hqdefault.jpg',

      },

      {

        'title': '15-Minute Daily Walk Workout',

        'subtitle': 'Brisk walking routine at home',

        'duration': '15:20',

        'url': 'https://youtu.be/mfRGabWhBcQ',

        'thumbnail': 'https://img.youtube.com/vi/mfRGabWhBcQ/hqdefault.jpg',

      },

      {

        'title': 'Heart Strong Aerobic Training',

        'subtitle': 'Boost stamina & cardiac health',

        'duration': '20:45',

        'url': 'https://youtu.be/M7qpPDkIIWw',

        'thumbnail': 'https://img.youtube.com/vi/M7qpPDkIIWw/hqdefault.jpg',

      },

      {

        'title': 'Safe Cardio for Beginners',

        'subtitle': 'Slow pace & heart-safe moves',

        'duration': '10:30',

        'url': 'https://youtu.be/aKQC07unLr0',

        'thumbnail': 'https://img.youtube.com/vi/aKQC07unLr0/hqdefault.jpg',

      },

      {

        'title': 'Post-Cardio Cool Down & Stretch',

        'subtitle': 'Lower heart rate & recover',

        'duration': '8:15',

        'url': 'https://youtu.be/-hSma-BRzoo',

        'thumbnail': 'https://img.youtube.com/vi/-hSma-BRzoo/hqdefault.jpg',

      },

    ];



    return Scaffold(

      backgroundColor: Colors.transparent,

      body: BottomFadeScroll(
            fadeColor: surfaceBg,
            child: CustomScrollView(

        physics: const BouncingScrollPhysics(),

        slivers: [

          // -------------------------------------------------------------

          // 🔝 APP BAR HEADER

          // -------------------------------------------------------------

          SliverAppBar(

            pinned: true,

            expandedHeight: 130.0,

            backgroundColor: primaryNavy,

            leading: IconButton(

              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),

              tooltip: 'Back',

              onPressed: () => Navigator.pop(context),

            ),

            actions: [

              IconButton(

                icon: const Icon(Icons.info_outline_rounded, color: Colors.white70),

                onPressed: () => _showExerciseGuidelines(context),

              ),

            ],

            flexibleSpace: FlexibleSpaceBar(

              titlePadding: const EdgeInsets.only(left: 56, bottom: 16, right: 16),

              title: Row(

                mainAxisSize: MainAxisSize.min,

                crossAxisAlignment: CrossAxisAlignment.center,

                children: [

                  SizedBox(

                    width: 30,

                    height: 30,

                    child: Lottie.asset(

                      'assets/animations/cardio_exercise.json',

                      fit: BoxFit.contain,

                      repeat: true,

                      errorBuilder: (context, error, stackTrace) {

                        return const Icon(Icons.directions_run_rounded, color: Color(0xFF2DD4BF), size: 22);

                      },

                    ),

                  ),

                  const SizedBox(width: 8),

                  const Expanded(

                    child: Column(

                      mainAxisSize: MainAxisSize.min,

                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [

                        Text(

                          'Cardio Exercise Routine',

                          style: TextStyle(

                            color: Colors.white,

                            fontSize: 16,

                            fontWeight: FontWeight.bold,

                          ),

                        ),

                        Text(

                          'Move more. Strengthen your heart.',

                          style: TextStyle(

                            color: Colors.white70,

                            fontSize: 10,

                            fontWeight: FontWeight.w400,

                          ),

                          maxLines: 1,

                          overflow: TextOverflow.ellipsis,

                        ),

                      ],

                    ),

                  ),

                ],

              ),

              background: Container(

                decoration: const BoxDecoration(

                  gradient: LinearGradient(

                    colors: [Color(0xFF0F2042), Color(0xFF064E3B)],

                    begin: Alignment.topLeft,

                    end: Alignment.bottomRight,

                  ),

                ),

              ),

            ),

          ),



          // -------------------------------------------------------------

          // 📋 MAIN BODY CONTENT

          // -------------------------------------------------------------

          SliverToBoxAdapter(

            child: Padding(

              padding: const EdgeInsets.all(16.0),

              child: Column(

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [

                  // 1. TOP ROW: EXERCISE CATEGORIES & WEEKLY GOAL

                  Row(

                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [

                      Expanded(child: _buildCategoriesCard()),

                      const SizedBox(width: 12),

                      Expanded(child: _buildWeeklyGoalCard()),

                    ],

                  ),



                  const SizedBox(height: 20),



                  // 2. MIDDLE ROW: TODAY'S ROUTINE & SCHEDULE

                  Row(

                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [

                      Expanded(child: _buildTodayRoutineCard(context)),

                      const SizedBox(width: 12),

                      Expanded(child: _buildScheduleCard()),

                    ],

                  ),



                  const SizedBox(height: 20),



                  // 3. BOTTOM ROW: INTENSITY GUIDE & SAFETY PROTOCOLS

                  Row(

                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [

                      Expanded(child: _buildIntensityGuideCard()),

                      const SizedBox(width: 12),

                      Expanded(child: _buildSafetyCard()),

                    ],

                  ),



                  const SizedBox(height: 28),



                  // 4. 🎥 EXERCISE VIDEO TUTORIALS CAROUSEL

                  Row(

                    children: [

                      Container(

                        padding: const EdgeInsets.all(4),

                        decoration: BoxDecoration(

                          color: const Color(0xFFEF4444).withValues(alpha: 0.12),

                          borderRadius: BorderRadius.circular(6),

                        ),

                        child: const Icon(

                          Icons.play_circle_filled_rounded,

                          color: Color(0xFFDC2626),

                          size: 22,

                        ),

                      ),

                      const SizedBox(width: 8),

                      const Text(

                        "CARDIO WORKOUT VIDEOS",

                        style: TextStyle(

                          fontSize: 16,

                          fontWeight: FontWeight.bold,

                          color: primaryNavy,

                          letterSpacing: 0.5,

                        ),

                      ),

                    ],

                  ),

                  const SizedBox(height: 14),



                  SizedBox(

                    height: 215,

                    child: ListView.separated(

                      controller: _videoScrollController,

                      scrollDirection: Axis.horizontal,

                      physics: const BouncingScrollPhysics(),

                      itemCount: exerciseVideos.length,

                      separatorBuilder: (ctx, idx) => const SizedBox(width: 14),

                      itemBuilder: (ctx, idx) {

                        final vid = exerciseVideos[idx];

                        return _buildVideoCard(

                          title: vid['title']!,

                          subtitle: vid['subtitle']!,

                          duration: vid['duration']!,

                          thumbnailUrl: vid['thumbnail']!,

                          onTap: () => _launchYouTubeVideo(vid['url']!),

                        );

                      },

                    ),

                  ),

                  const SizedBox(height: 10),
                  HorizontalScrollIndicator(controller: _videoScrollController),



                  const SizedBox(height: 35),

                ],

              ),

            ),

          ),

        ],

      ),
          ),

    );

  }



  // -------------------------------------------------------------

  // 🧱 SECTION WIDGETS

  // -------------------------------------------------------------



  // 1. Exercise Categories

  Widget _buildCategoriesCard() {

    return Container(

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: Colors.grey.shade200),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          const Row(

            children: [

              Icon(Icons.directions_run_rounded, color: Color(0xFF0284C7), size: 18),

              SizedBox(width: 6),

              Text(

                "Exercise Types",

                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F2042)),

              ),

            ],

          ),

          const SizedBox(height: 10),

          _buildCategoryItem("🚶", "Walking", "Beginner-friendly, low impact", const Color(0xFF10B981)),

          _buildCategoryItem("🚶‍♂️", "Brisk Walk", "Moderate intensity", const Color(0xFF0EA5E9)),

          _buildCategoryItem("🚴", "Cycling", "Low-impact indoor/outdoor", const Color(0xFF6366F1)),

          _buildCategoryItem("🏃", "Jogging", "Builds aerobic endurance", const Color(0xFFF59E0B)),

          _buildCategoryItem("🏊", "Swimming", "Full-body joint-friendly", const Color(0xFF06B6D4)),

        ],

      ),

    );

  }



  Widget _buildCategoryItem(String emoji, String title, String desc, Color color) {

    return Container(

      margin: const EdgeInsets.only(bottom: 6),

      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),

      decoration: BoxDecoration(

        color: color.withValues(alpha: 0.06),

        borderRadius: BorderRadius.circular(10),

      ),

      child: Row(

        children: [

          Text(emoji, style: const TextStyle(fontSize: 16)),

          const SizedBox(width: 8),

          Expanded(

            child: Column(

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [

                Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),

                Text(desc, style: TextStyle(fontSize: 9, color: Colors.grey.shade600)),

              ],

            ),

          ),

        ],

      ),

    );

  }



  // 2. Weekly Cardio Goal

  Widget _buildWeeklyGoalCard() {

    final int minutesDone = _weeklyMinutesDone.clamp(0, _weeklyGoalMinutes * 2);

    final double progress = _weeklyGoalMinutes == 0

        ? 0

        : (minutesDone / _weeklyGoalMinutes).clamp(0.0, 1.0);

    final int percent = (_weeklyGoalMinutes == 0)

        ? 0

        : ((minutesDone / _weeklyGoalMinutes) * 100).clamp(0, 100).round();



    return Container(

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: Colors.grey.shade200),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          const Row(

            children: [

              Icon(Icons.track_changes_rounded, color: Color(0xFF0D9488), size: 18),

              SizedBox(width: 6),

              Text(

                "Weekly Cardio Goal",

                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F2042)),

              ),

            ],

          ),

          const SizedBox(height: 10),

          // Real progress, tracked from completed workout sessions this week.

          Center(

            child: Column(

              children: [

                SizedBox(

                  width: 75,

                  height: 75,

                  child: Stack(

                    alignment: Alignment.center,

                    children: [

                      SizedBox(

                        width: 75,

                        height: 75,

                        child: CircularProgressIndicator(

                          value: _loadingProgress ? 0 : progress,

                          strokeWidth: 6,

                          strokeCap: StrokeCap.round,

                          backgroundColor: const Color(0xFFE2E8F0),

                          valueColor: const AlwaysStoppedAnimation(Color(0xFF0D9488)),

                        ),

                      ),

                      Column(

                        mainAxisSize: MainAxisSize.min,

                        children: [

                          Text("$minutesDone", style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F2042))),

                          const Text("/$_weeklyGoalMinutes min", style: TextStyle(fontSize: 8.5, color: Colors.grey)),

                        ],

                      ),

                    ],

                  ),

                ),

                const SizedBox(height: 6),

                Text("$percent% Completed", style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF0D9488))),

              ],

            ),

          ),

          const SizedBox(height: 8),

          Container(

            padding: const EdgeInsets.all(6),

            decoration: BoxDecoration(

              color: Colors.teal.shade50,

              borderRadius: BorderRadius.circular(8),

            ),

            child: Row(

              children: [

                const Icon(Icons.star_rounded, color: Color(0xFF0D9488), size: 14),

                const SizedBox(width: 4),

                Expanded(

                  child: Text(

                    "Aim for at least 150 mins of moderate aerobic activity weekly.",

                    style: TextStyle(fontSize: 9, color: Colors.teal.shade900),

                  ),

                ),

              ],

            ),

          ),

        ],

      ),

    );

  }



  // 3. Today's Exercise Routine

  Widget _buildTodayRoutineCard(BuildContext context) {

    return Container(

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: Colors.grey.shade200),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          const Row(

            children: [

              Icon(Icons.fitness_center_rounded, color: Color(0xFFF59E0B), size: 16),

              SizedBox(width: 6),

              Text(

                "Today's Routine",

                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F2042)),

              ),

            ],

          ),

          const SizedBox(height: 10),

          _buildRoutineStep("1", "Warm Up", "Easy walking + gentle stretch", "5 min", const Color(0xFF10B981)),

          _buildRoutineStep("2", "Brisk Walk", "Moderate target pace", "20 min", const Color(0xFF0284C7)),

          _buildRoutineStep("3", "Active Cardio", "Cycling / Jogging", "10 min", const Color(0xFFF59E0B)),

          _buildRoutineStep("4", "Cool Down", "Slow recovery walk", "5 min", const Color(0xFF6366F1)),

          const SizedBox(height: 8),

          SizedBox(

            width: double.infinity,

            height: 32,

            child: ElevatedButton(

              onPressed: () async {

                final int? completedMinutes = await Navigator.push<int>(

                  context,

                  MaterialPageRoute(

                    builder: (context) => const WorkoutTimerScreen(

                      workoutTitle: "Today's Routine",

                      steps: [

                        WorkoutStep(

                          title: 'Warm Up',

                          subtitle: 'Easy walking + gentle stretch',

                          minutes: 5,

                          color: Color(0xFF10B981),

                          icon: Icons.self_improvement_rounded,

                          iconAsset: 'assets/images/warm_up_icon.png',

                        ),

                        WorkoutStep(

                          title: 'Brisk Walk',

                          subtitle: 'Moderate target pace',

                          minutes: 20,

                          color: Color(0xFF0284C7),

                          icon: Icons.directions_walk_rounded,

                          iconAsset: 'assets/images/brisk_walk_icon.png',

                        ),

                        WorkoutStep(

                          title: 'Active Cardio',

                          subtitle: 'Cycling / Jogging',

                          minutes: 10,

                          color: Color(0xFFF59E0B),

                          icon: Icons.directions_run_rounded,

                          iconAsset: 'assets/images/active_cardio_icon.png',

                        ),

                        WorkoutStep(

                          title: 'Cool Down',

                          subtitle: 'Slow recovery walk',

                          minutes: 5,

                          color: Color(0xFF6366F1),

                          icon: Icons.spa_rounded,

                          iconAsset: 'assets/images/cool_down_icon.png',

                        ),

                      ],

                    ),

                  ),

                );

                if (completedMinutes != null && completedMinutes > 0) {

                  await _recordWorkoutCompletion(completedMinutes);

                }

              },

              style: ElevatedButton.styleFrom(

                backgroundColor: const Color(0xFF0D9488),

                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),

                padding: EdgeInsets.zero,

              ),

              child: const Text(

                "▶ Start Workout (40m)",

                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),

              ),

            ),

          ),

        ],

      ),

    );

  }



  Widget _buildRoutineStep(String num, String title, String desc, String time, Color color) {

    return Padding(

      padding: const EdgeInsets.only(bottom: 6.0),

      child: Row(

        children: [

          CircleAvatar(

            radius: 9,

            backgroundColor: color,

            child: Text(num, style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold)),

          ),

          const SizedBox(width: 6),

          Expanded(

            child: Column(

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [

                Text(title, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),

                Text(desc, style: TextStyle(fontSize: 8.5, color: Colors.grey.shade600)),

              ],

            ),

          ),

          Text(time, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: color)),

        ],

      ),

    );

  }



  // 4. Exercise Schedule

  Widget _buildScheduleCard() {

    final int todayIndex = DateTime.now().weekday - 1; // 0=Mon .. 6=Sun

    final int plannedTotalMinutes = _weeklyPlan.fold(0, (sum, row) {

      final match = RegExp(r'(\d+)').firstMatch(row['duration']!);

      return sum + (match != null ? int.parse(match.group(1)!) : 0);

    });



    return Container(

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: Colors.grey.shade200),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          const Row(

            children: [

              Icon(Icons.calendar_month_rounded, color: Color(0xFF6366F1), size: 16),

              SizedBox(width: 6),

              Text(

                "This Week's Plan",

                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F2042)),

              ),

            ],

          ),

          const SizedBox(height: 2),

          Text(

            "Only today reflects a completed workout \u2014 the rest is your suggested plan.",

            style: TextStyle(fontSize: 8.5, color: Colors.grey.shade500),

          ),

          const SizedBox(height: 8),

          for (int i = 0; i < _weeklyPlan.length; i++)

            _buildScheduleRow(

              _weeklyPlan[i]['day']!,

              _weeklyPlan[i]['activity']!,

              _weeklyPlan[i]['duration']!,

              isToday: i == todayIndex,

              completedToday: _completedToday,

            ),

          const Divider(height: 10),

          Row(

            mainAxisAlignment: MainAxisAlignment.spaceBetween,

            children: [

              const Text("Planned Total:", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),

              Text("$plannedTotalMinutes min", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0D9488))),

            ],

          ),

        ],

      ),

    );

  }



  Widget _buildScheduleRow(String day, String act, String dur, {required bool isToday, required bool completedToday}) {

    final bool showCompleted = isToday && completedToday;



    return Container(

      margin: const EdgeInsets.only(bottom: 4.0),

      padding: EdgeInsets.symmetric(horizontal: isToday ? 6 : 0, vertical: isToday ? 3 : 0),

      decoration: isToday

          ? BoxDecoration(

              color: const Color(0xFF0D9488).withValues(alpha: 0.06),

              borderRadius: BorderRadius.circular(6),

            )

          : null,

      child: Row(

        mainAxisAlignment: MainAxisAlignment.spaceBetween,

        children: [

          Text(

            day,

            style: TextStyle(

              fontSize: 9.5,

              fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,

              color: isToday ? const Color(0xFF0D9488) : Colors.black87,

            ),

          ),

          Text(act, style: TextStyle(fontSize: 9.5, color: Colors.grey.shade700)),

          Text(dur, style: const TextStyle(fontSize: 9.5)),

          if (showCompleted)

            const Icon(Icons.check_circle_rounded, size: 13, color: Color(0xFF10B981))

          else if (isToday)

            const Icon(Icons.radio_button_unchecked_rounded, size: 13, color: Color(0xFF0D9488))

          else

            Icon(Icons.remove_rounded, size: 13, color: Colors.grey.shade300),

        ],

      ),

    );

  }



  // 5. Intensity Guide

  Widget _buildIntensityGuideCard() {

    return Container(

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: Colors.grey.shade200),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          const Row(

            children: [

              Icon(Icons.speed_rounded, color: Color(0xFF0284C7), size: 16),

              SizedBox(width: 4),

              Text("Intensity Guide", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F2042))),

            ],

          ),

          const SizedBox(height: 8),

          _buildIntensityItem("Light", "50-60% HR", "Easy breathing, can talk freely.", const Color(0xFF10B981)),

          _buildIntensityItem("Moderate", "60-70% HR", "Faster breathing, can talk not sing.", const Color(0xFFF59E0B)),

          _buildIntensityItem("Vigorous", "70-85% HR", "Heavy breathing, short sentences only.", const Color(0xFFEF4444)),

        ],

      ),

    );

  }



  Widget _buildIntensityItem(String title, String hr, String desc, Color color) {

    return Container(

      margin: const EdgeInsets.only(bottom: 6),

      padding: const EdgeInsets.all(6),

      decoration: BoxDecoration(

        color: color.withValues(alpha: 0.06),

        borderRadius: BorderRadius.circular(8),

        border: Border.all(color: color.withValues(alpha: 0.2)),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          Row(

            mainAxisAlignment: MainAxisAlignment.spaceBetween,

            children: [

              Text(title, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: color)),

              Text(hr, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: color)),

            ],

          ),

          const SizedBox(height: 2),

          Text(desc, style: TextStyle(fontSize: 8.5, color: Colors.blueGrey.shade800)),

        ],

      ),

    );

  }



  // 6. Safety Card

  Widget _buildSafetyCard() {

    return Container(

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          const Row(

            children: [

              Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 16),

              SizedBox(width: 4),

              Text("Stop If You Feel:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: Color(0xFFDC2626))),

            ],

          ),

          const SizedBox(height: 6),

          _buildWarningItem("Chest pain or tightness"),

          _buildWarningItem("Severe shortness of breath"),

          _buildWarningItem("Dizziness or lightheadedness"),

          _buildWarningItem("Irregular or rapid heartbeat"),

          const SizedBox(height: 6),

          Container(

            padding: const EdgeInsets.all(6),

            decoration: BoxDecoration(

              color: Colors.red.shade50,

              borderRadius: BorderRadius.circular(6),

            ),

            child: const Text(

              "Consult your doctor before initiating new high-intensity cardio exercises.",

              style: TextStyle(fontSize: 8.5, color: Color(0xFF991B1B)),

            ),

          ),

        ],

      ),

    );

  }



  Widget _buildWarningItem(String text) {

    return Padding(

      padding: const EdgeInsets.only(bottom: 3.0),

      child: Row(

        children: [

          const Icon(Icons.circle, size: 4, color: Color(0xFFDC2626)),

          const SizedBox(width: 5),

          Expanded(

            child: Text(

              text,

              style: const TextStyle(fontSize: 9.5, color: Colors.black87),

            ),

          ),

        ],

      ),

    );

  }



  // 7. Video Card

  Widget _buildVideoCard({

    required String title,

    required String subtitle,

    required String duration,

    required String thumbnailUrl,

    required VoidCallback onTap,

  }) {

    return Container(

      width: 230,

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: Colors.grey.shade200),

        boxShadow: [

          BoxShadow(

            color: Colors.black.withValues(alpha: 0.04),

            blurRadius: 8,

            offset: const Offset(0, 4),

          ),

        ],

      ),

      child: Material(

        color: Colors.transparent,

        child: InkWell(

          borderRadius: BorderRadius.circular(16),

          onTap: onTap,

          child: Column(

            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              Stack(

                children: [

                  ClipRRect(

                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),

                    child: Image.network(

                      thumbnailUrl,

                      height: 115,

                      width: double.infinity,

                      fit: BoxFit.cover,

                      errorBuilder: (ctx, err, stack) => Container(

                        height: 115,

                        color: const Color(0xFF0F2042),

                        alignment: Alignment.center,

                        child: const Icon(Icons.videocam_rounded, color: Colors.white54, size: 36),

                      ),

                    ),

                  ),

                  Positioned.fill(

                    child: Center(

                      child: Container(

                        padding: const EdgeInsets.all(7),

                        decoration: BoxDecoration(

                          color: Colors.black.withValues(alpha: 0.55),

                          shape: BoxShape.circle,

                        ),

                        child: const Icon(

                          Icons.play_arrow_rounded,

                          color: Colors.white,

                          size: 24,

                        ),

                      ),

                    ),

                  ),

                  Positioned(

                    bottom: 6,

                    right: 6,

                    child: Container(

                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),

                      decoration: BoxDecoration(

                        color: Colors.black87,

                        borderRadius: BorderRadius.circular(4),

                      ),

                      child: Text(

                        duration,

                        style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),

                      ),

                    ),

                  ),

                ],

              ),

              Padding(

                padding: const EdgeInsets.all(8.0),

                child: Column(

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [

                    Text(

                      title,

                      maxLines: 1,

                      overflow: TextOverflow.ellipsis,

                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2042)),

                    ),

                    const SizedBox(height: 2),

                    Text(

                      subtitle,

                      maxLines: 1,

                      overflow: TextOverflow.ellipsis,

                      style: TextStyle(fontSize: 10, color: Colors.blueGrey.shade600),

                    ),

                    const SizedBox(height: 6),

                    const Row(

                      children: [

                        Text(

                          "Watch Video",

                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFFDC2626)),

                        ),

                        SizedBox(width: 3),

                        Icon(Icons.arrow_forward_ios_rounded, size: 9, color: Color(0xFFDC2626)),

                      ],

                    ),

                  ],

                ),

              ),

            ],

          ),

        ),

      ),

    );

  }



  void _showExerciseGuidelines(BuildContext context) {

    showDialog(

      context: context,

      builder: (ctx) => AlertDialog(

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

        title: const Text("Cardio Safety Guidelines", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),

        content: const Text(

          "Physical exercise recommendations align with AHA guidelines: 150 minutes of moderate aerobic activity or 75 minutes of vigorous activity per week. Always warm up and stay hydrated.",

          style: TextStyle(fontSize: 12.5, height: 1.4),

        ),

        actions: [

          TextButton(

            onPressed: () => Navigator.pop(ctx),

            child: const Text("Close"),

          ),

        ],

      ),

    );

  }

}