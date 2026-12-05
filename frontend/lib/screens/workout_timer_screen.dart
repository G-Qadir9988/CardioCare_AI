import 'dart:async';

import 'package:flutter/material.dart';
import 'widgets/bottom_fade_scroll.dart';



/// A single step in a guided workout (e.g. "Warm Up", "Brisk Walk").

class WorkoutStep {

  final String title;

  final String subtitle;

  final int minutes;

  final Color color;

  final IconData icon;

  final String iconAsset;



  const WorkoutStep({

    required this.title,

    required this.subtitle,

    required this.minutes,

    required this.color,

    required this.icon,

    required this.iconAsset,

  });

}



enum _StepOutcome { pending, completed, skipped }



/// Full-screen guided workout timer. Walks through [steps] one at a time,

/// counting down each step automatically and advancing to the next when

/// time runs out. Pure local state -- no backend/Firestore dependency, so

/// it's safe to drop into the FYP demo without any server wiring.

class WorkoutTimerScreen extends StatefulWidget {

  final String workoutTitle;

  final List<WorkoutStep> steps;



  const WorkoutTimerScreen({

    super.key,

    required this.workoutTitle,

    required this.steps,

  });



  @override

  State<WorkoutTimerScreen> createState() => _WorkoutTimerScreenState();

}



class _WorkoutTimerScreenState extends State<WorkoutTimerScreen> {

  static const Color primaryNavy = Color(0xFF0F2042);

  static const Color accentTeal = Color(0xFF0D9488);

  static const Color surfaceBg = Color(0xFFF8FAFC);



  late int _currentStepIndex;

  late int _secondsLeftInStep;

  late List<_StepOutcome> _outcomes;

  Timer? _timer;

  bool _isPaused = false;

  bool _isFinished = false;



  @override

  void initState() {

    super.initState();

    _currentStepIndex = 0;

    _secondsLeftInStep = widget.steps.first.minutes * 60;

    _outcomes = List.filled(widget.steps.length, _StepOutcome.pending);

    _startTicking();

  }



  @override

  void dispose() {

    _timer?.cancel();

    super.dispose();

  }



  WorkoutStep get _currentStep => widget.steps[_currentStepIndex];

  bool get _isLastStep => _currentStepIndex == widget.steps.length - 1;



  int get _totalSeconds =>

      widget.steps.fold(0, (sum, s) => sum + s.minutes * 60);



  int get _elapsedSeconds {

    int elapsed = 0;

    for (int i = 0; i < _currentStepIndex; i++) {

      elapsed += widget.steps[i].minutes * 60;

    }

    final currentStepTotal = _currentStep.minutes * 60;

    elapsed += (currentStepTotal - _secondsLeftInStep);

    return elapsed;

  }



  int get _completedCount =>

      _outcomes.where((o) => o == _StepOutcome.completed).length;

  int get _skippedCount =>

      _outcomes.where((o) => o == _StepOutcome.skipped).length;



  // Only steps that actually finished their countdown count toward the

  // caller's weekly goal -- a skipped step contributes 0 minutes.

  int get _completedMinutesTotal {

    int total = 0;

    for (int i = 0; i < widget.steps.length; i++) {

      if (_outcomes[i] == _StepOutcome.completed) {

        total += widget.steps[i].minutes;

      }

    }

    return total;

  }



  void _startTicking() {

    _timer?.cancel();

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {

      if (_isPaused || _isFinished) return;

      setState(() {

        if (_secondsLeftInStep > 0) {

          _secondsLeftInStep--;

        } else {

          _advanceStep(outcome: _StepOutcome.completed);

        }

      });

    });

  }



  void _advanceStep({required _StepOutcome outcome}) {

    _outcomes[_currentStepIndex] = outcome;

    if (!_isLastStep) {

      _currentStepIndex++;

      _secondsLeftInStep = _currentStep.minutes * 60;

    } else {

      _finishWorkout();

    }

  }



  void _finishWorkout() {

    _timer?.cancel();

    setState(() => _isFinished = true);

  }



  void _togglePause() {

    setState(() => _isPaused = !_isPaused);

  }



  void _skipStep() {

    setState(() => _advanceStep(outcome: _StepOutcome.skipped));

  }



  void _exitEarly() async {

    final bool? confirmed = await showDialog<bool>(

      context: context,

      builder: (ctx) => AlertDialog(

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

        title: const Text('End workout?'),

        content: const Text('Your progress for this session won\'t be saved.'),

        actions: [

          TextButton(

            onPressed: () => Navigator.pop(ctx, false),

            child: const Text('Keep Going'),

          ),

          TextButton(

            onPressed: () => Navigator.pop(ctx, true),

            child: const Text('End Workout', style: TextStyle(color: Colors.red)),

          ),

        ],

      ),

    );

    if (confirmed == true && mounted) {

      Navigator.pop(context, _completedMinutesTotal);

    }

  }



  String _formatTime(int totalSeconds) {

    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');

    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');

    return '$minutes:$seconds';

  }



  Widget _stepIcon(WorkoutStep step, {double size = 22, Color? color}) {

    return Image.asset(

      step.iconAsset,

      width: size,

      height: size,

      fit: BoxFit.contain,

      errorBuilder: (context, error, stackTrace) {

        // Falls back to a Material icon if the flat icon file hasn't been

        // added/renamed yet, so the timer never breaks over a missing asset.

        return Icon(step.icon, size: size, color: color ?? step.color);

      },

    );

  }



  @override

  Widget build(BuildContext context) {

    if (_isFinished) {

      return _buildCompletionView();

    }



    final currentStep = _currentStep;

    final stepTotalSeconds = currentStep.minutes * 60;

    final stepProgress = stepTotalSeconds == 0

        ? 1.0

        : (stepTotalSeconds - _secondsLeftInStep) / stepTotalSeconds;

    final overallProgress = _totalSeconds == 0 ? 1.0 : _elapsedSeconds / _totalSeconds;

    final nextStep = _isLastStep ? null : widget.steps[_currentStepIndex + 1];



    return Scaffold(

      backgroundColor: Colors.transparent,

      body: SafeArea(

        child: Column(

          children: [

            // Gradient top bar

            Container(

              padding: const EdgeInsets.fromLTRB(12, 12, 20, 20),

              decoration: const BoxDecoration(

                gradient: LinearGradient(

                  begin: Alignment.topLeft,

                  end: Alignment.bottomRight,

                  colors: [primaryNavy, Color(0xFF0F766E)],

                ),

                borderRadius: BorderRadius.only(

                  bottomLeft: Radius.circular(28),

                  bottomRight: Radius.circular(28),

                ),

              ),

              child: Column(

                children: [

                  Row(

                    children: [

                      InkWell(

                        borderRadius: BorderRadius.circular(20),

                        onTap: _exitEarly,

                        child: const Padding(

                          padding: EdgeInsets.all(8.0),

                          child: Icon(Icons.close_rounded, color: Colors.white),

                        ),

                      ),

                      Expanded(

                        child: Text(

                          widget.workoutTitle,

                          textAlign: TextAlign.center,

                          style: const TextStyle(

                            fontSize: 16,

                            fontWeight: FontWeight.w800,

                            color: Colors.white,

                          ),

                        ),

                      ),

                      const SizedBox(width: 40),

                    ],

                  ),

                  const SizedBox(height: 14),

                  ClipRRect(

                    borderRadius: BorderRadius.circular(8),

                    child: LinearProgressIndicator(

                      value: overallProgress.clamp(0.0, 1.0),

                      minHeight: 7,

                      backgroundColor: Colors.white.withValues(alpha: 0.18),

                      valueColor: const AlwaysStoppedAnimation(Colors.white),

                    ),

                  ),

                  const SizedBox(height: 6),

                  Row(

                    mainAxisAlignment: MainAxisAlignment.spaceBetween,

                    children: [

                      Text(

                        'Step ${_currentStepIndex + 1} of ${widget.steps.length}',

                        style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600),

                      ),

                      Text(

                        '${_formatTime(_elapsedSeconds)} / ${_formatTime(_totalSeconds)}',

                        style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),

                      ),

                    ],

                  ),

                ],

              ),

            ),



            Expanded(

              child: BottomFadeScroll(
            fadeColor: surfaceBg,
            child: SingleChildScrollView(

                padding: const EdgeInsets.symmetric(horizontal: 24.0),

                child: Column(

                  children: [

                    const SizedBox(height: 20),



                    // Current step icon badge

                    Container(

                      width: 56,

                      height: 56,

                      decoration: BoxDecoration(

                        color: currentStep.color.withValues(alpha: 0.12),

                        shape: BoxShape.circle,

                      ),

                      child: Center(child: _stepIcon(currentStep, size: 28)),

                    ),

                    const SizedBox(height: 12),

                    Text(

                      currentStep.title,

                      style: const TextStyle(

                        fontSize: 24,

                        fontWeight: FontWeight.w800,

                        color: primaryNavy,

                      ),

                    ),

                    const SizedBox(height: 4),

                    Text(

                      currentStep.subtitle,

                      style: TextStyle(fontSize: 13, color: Colors.blueGrey.shade500),

                    ),



                    const SizedBox(height: 28),



                    // Circular step timer

                    SizedBox(

                      width: 220,

                      height: 220,

                      child: Stack(

                        alignment: Alignment.center,

                        children: [

                          Container(

                            width: 220,

                            height: 220,

                            decoration: BoxDecoration(

                              shape: BoxShape.circle,

                              boxShadow: [

                                BoxShadow(

                                  color: currentStep.color.withValues(alpha: 0.18),

                                  blurRadius: 24,

                                  spreadRadius: 4,

                                ),

                              ],

                            ),

                          ),

                          SizedBox(

                            width: 220,

                            height: 220,

                            child: CircularProgressIndicator(

                              value: stepProgress.clamp(0.0, 1.0),

                              strokeWidth: 10,

                              strokeCap: StrokeCap.round,

                              backgroundColor: const Color(0xFFE2E8F0),

                              valueColor: AlwaysStoppedAnimation(currentStep.color),

                            ),

                          ),

                          Column(

                            mainAxisSize: MainAxisSize.min,

                            children: [

                              Text(

                                _formatTime(_secondsLeftInStep),

                                style: const TextStyle(

                                  fontSize: 40,

                                  fontWeight: FontWeight.w800,

                                  color: primaryNavy,

                                ),

                              ),

                              Text(

                                _isPaused ? 'PAUSED' : 'REMAINING',

                                style: TextStyle(

                                  fontSize: 11,

                                  fontWeight: FontWeight.w700,

                                  color: _isPaused ? Colors.orange.shade700 : Colors.grey,

                                  letterSpacing: 1,

                                ),

                              ),

                            ],

                          ),

                        ],

                      ),

                    ),



                    const SizedBox(height: 18),



                    if (nextStep != null)

                      Container(

                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),

                        decoration: BoxDecoration(

                          color: Colors.white,

                          borderRadius: BorderRadius.circular(12),

                          border: Border.all(color: Colors.grey.shade200),

                        ),

                        child: Row(

                          mainAxisSize: MainAxisSize.min,

                          children: [

                            Text('Up next: ', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),

                            _stepIcon(nextStep, size: 14),

                            const SizedBox(width: 5),

                            Text(

                              '${nextStep.title} \u00b7 ${nextStep.minutes} min',

                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: primaryNavy),

                            ),

                          ],

                        ),

                      )

                    else

                      Container(

                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),

                        decoration: BoxDecoration(

                          color: accentTeal.withValues(alpha: 0.1),

                          borderRadius: BorderRadius.circular(12),

                        ),

                        child: const Text(

                          'Final step \u2014 finish strong!',

                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accentTeal),

                        ),

                      ),



                    const SizedBox(height: 24),



                    // Step strip

                    SizedBox(

                      height: 64,

                      child: ListView.separated(

                        scrollDirection: Axis.horizontal,

                        itemCount: widget.steps.length,

                        separatorBuilder: (_, __) => const SizedBox(width: 8),

                        itemBuilder: (context, index) {

                          final step = widget.steps[index];

                          final outcome = _outcomes[index];

                          final bool isCurrent = index == _currentStepIndex;

                          final bool isDone = outcome != _StepOutcome.pending;

                          return Container(

                            width: 84,

                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),

                            decoration: BoxDecoration(

                              color: isCurrent ? step.color.withValues(alpha: 0.12) : Colors.white,

                              borderRadius: BorderRadius.circular(12),

                              border: Border.all(

                                color: isCurrent ? step.color : Colors.grey.shade200,

                                width: isCurrent ? 1.4 : 1,

                              ),

                            ),

                            child: Column(

                              mainAxisAlignment: MainAxisAlignment.center,

                              children: [

                                if (outcome == _StepOutcome.completed)

                                  const Icon(Icons.check_circle_rounded, size: 16, color: Colors.green)

                                else if (outcome == _StepOutcome.skipped)

                                  Icon(Icons.skip_next_rounded, size: 16, color: Colors.grey.shade400)

                                else

                                  _stepIcon(step, size: 16),

                                const SizedBox(height: 4),

                                Text(

                                  step.title,

                                  maxLines: 1,

                                  overflow: TextOverflow.ellipsis,

                                  style: TextStyle(

                                    fontSize: 10,

                                    fontWeight: FontWeight.w700,

                                    color: isDone && !isCurrent ? Colors.grey : primaryNavy,

                                  ),

                                ),

                              ],

                            ),

                          );

                        },

                      ),

                    ),



                    const SizedBox(height: 20),

                  ],

                ),

              ),
          ),

            ),



            // Controls

            Padding(

              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),

              child: Row(

                children: [

                  Expanded(

                    child: OutlinedButton(

                      onPressed: _skipStep,

                      style: OutlinedButton.styleFrom(

                        padding: const EdgeInsets.symmetric(vertical: 14),

                        side: BorderSide(color: Colors.grey.shade300),

                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),

                      ),

                      child: const Text(

                        'Skip Step',

                        style: TextStyle(fontWeight: FontWeight.w700, color: primaryNavy),

                      ),

                    ),

                  ),

                  const SizedBox(width: 12),

                  Expanded(

                    flex: 2,

                    child: ElevatedButton.icon(

                      onPressed: _togglePause,

                      icon: Icon(_isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded),

                      label: Text(_isPaused ? 'Resume' : 'Pause'),

                      style: ElevatedButton.styleFrom(

                        backgroundColor: accentTeal,

                        foregroundColor: Colors.white,

                        padding: const EdgeInsets.symmetric(vertical: 14),

                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),

                      ),

                    ),

                  ),

                ],

              ),

            ),

          ],

        ),

      ),

    );

  }



  Widget _buildCompletionView() {

    final totalSteps = widget.steps.length;

    return Scaffold(

      backgroundColor: Colors.transparent,

      body: SafeArea(

        child: Padding(

          padding: const EdgeInsets.symmetric(horizontal: 28.0),

          child: BottomFadeScroll(
            fadeColor: surfaceBg,
            child: SingleChildScrollView(

            child: Column(

              children: [

                const SizedBox(height: 40),

                Container(

                  width: 100,

                  height: 100,

                  decoration: BoxDecoration(

                    gradient: const LinearGradient(

                      colors: [accentTeal, Color(0xFF0F766E)],

                      begin: Alignment.topLeft,

                      end: Alignment.bottomRight,

                    ),

                    shape: BoxShape.circle,

                    boxShadow: [

                      BoxShadow(

                        color: accentTeal.withValues(alpha: 0.35),

                        blurRadius: 24,

                        spreadRadius: 2,

                      ),

                    ],

                  ),

                  child: const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 52),

                ),

                const SizedBox(height: 24),

                const Text(

                  'Workout Complete!',

                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: primaryNavy),

                ),

                const SizedBox(height: 8),

                Text(

                  'Great job \u2014 your heart thanks you.',

                  textAlign: TextAlign.center,

                  style: TextStyle(fontSize: 13.5, color: Colors.blueGrey.shade500, height: 1.4),

                ),



                const SizedBox(height: 28),



                // Stats row

                Row(

                  children: [

                    Expanded(

                      child: _statCard(

                        icon: Icons.timer_rounded,

                        label: 'Total Time',

                        value: _formatTime(_totalSeconds),

                        color: primaryNavy,

                      ),

                    ),

                    const SizedBox(width: 12),

                    Expanded(

                      child: _statCard(

                        icon: Icons.check_circle_rounded,

                        label: 'Completed',

                        value: '$_completedCount / $totalSteps',

                        color: accentTeal,

                      ),

                    ),

                  ],

                ),

                if (_skippedCount > 0) ...[

                  const SizedBox(height: 12),

                  _statCard(

                    icon: Icons.skip_next_rounded,

                    label: 'Steps Skipped',

                    value: '$_skippedCount',

                    color: Colors.orange.shade700,

                    fullWidth: true,

                  ),

                ],



                const SizedBox(height: 24),



                // Step-by-step summary

                Container(

                  padding: const EdgeInsets.all(16),

                  decoration: BoxDecoration(

                    color: Colors.white,

                    borderRadius: BorderRadius.circular(16),

                    border: Border.all(color: Colors.grey.shade200),

                  ),

                  child: Column(

                    children: List.generate(widget.steps.length, (index) {

                      final step = widget.steps[index];

                      final outcome = _outcomes[index];

                      final isLast = index == widget.steps.length - 1;

                      return Padding(

                        padding: EdgeInsets.only(bottom: isLast ? 0 : 12),

                        child: Row(

                          children: [

                            _stepIcon(step, size: 18),

                            const SizedBox(width: 10),

                            Expanded(

                              child: Text(

                                step.title,

                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: primaryNavy),

                              ),

                            ),

                            Icon(

                              outcome == _StepOutcome.skipped

                                  ? Icons.skip_next_rounded

                                  : Icons.check_circle_rounded,

                              size: 18,

                              color: outcome == _StepOutcome.skipped ? Colors.grey.shade400 : Colors.green,

                            ),

                          ],

                        ),

                      );

                    }),

                  ),

                ),



                const SizedBox(height: 28),

                SizedBox(

                  width: double.infinity,

                  child: ElevatedButton(

                    onPressed: () => Navigator.pop(context, _completedMinutesTotal),

                    style: ElevatedButton.styleFrom(

                      backgroundColor: accentTeal,

                      foregroundColor: Colors.white,

                      padding: const EdgeInsets.symmetric(vertical: 16),

                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),

                    ),

                    child: const Text('Done', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),

                  ),

                ),

                const SizedBox(height: 20),

              ],

            ),

          ),
          ),

        ),

      ),

    );

  }



  Widget _statCard({

    required IconData icon,

    required String label,

    required String value,

    required Color color,

    bool fullWidth = false,

  }) {

    return Container(

      width: fullWidth ? double.infinity : null,

      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),

      decoration: BoxDecoration(

        color: color.withValues(alpha: 0.08),

        borderRadius: BorderRadius.circular(14),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          Icon(icon, color: color, size: 18),

          const SizedBox(height: 8),

          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),

          const SizedBox(height: 2),

          Text(label, style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade400)),

        ],

      ),

    );

  }

}