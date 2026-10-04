import 'package:flutter/material.dart';

/// Wraps any scrollable widget (SingleChildScrollView, ListView, etc.) and
/// overlays a soft gradient fade along its bottom edge to hint that more
/// content sits below the fold -- a subtler alternative to a visible
/// scrollbar.
///
/// The fade is fully automatic:
/// - It never appears if the content doesn't actually overflow the screen.
/// - It fades itself out once the user has scrolled within
///   [nearBottomThreshold] pixels of the end of the list.
/// - It reappears if the content grows again (e.g. more items load) and
///   the scroll position is no longer near the bottom.
///
/// Usage -- just wrap the existing scroll view, no changes needed inside it:
/// ```dart
/// BottomFadeScroll(
///   fadeColor: surfaceBg, // match the screen's background color
///   child: SingleChildScrollView(
///     child: ...,
///   ),
/// )
/// ```
class BottomFadeScroll extends StatefulWidget {
  final Widget child;
  final Color fadeColor;
  final double fadeHeight;
  final double nearBottomThreshold;

  const BottomFadeScroll({
    super.key,
    required this.child,
    this.fadeColor = Colors.white,
    this.fadeHeight = 32,
    this.nearBottomThreshold = 20,
  });

  @override
  State<BottomFadeScroll> createState() => _BottomFadeScrollState();
}

class _BottomFadeScrollState extends State<BottomFadeScroll> {
  bool _showFade = false;

  void _updateFadeFromMetrics(ScrollMetrics m) {
    if (!m.hasContentDimensions) return;
    final hasOverflow = m.maxScrollExtent > 0;
    final nearBottom = m.pixels >= m.maxScrollExtent - widget.nearBottomThreshold;
    final show = hasOverflow && !nearBottom;
    if (show == _showFade) return;
    // Defer the setState to after this frame -- scroll/metrics
    // notifications can be dispatched during layout, and calling
    // setState synchronously there can trip Flutter's build-phase guard.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && show != _showFade) {
        setState(() => _showFade = show);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) {
        _updateFadeFromMetrics(notification.metrics);
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          _updateFadeFromMetrics(notification.metrics);
          return false;
        },
        child: Stack(
          children: [
            widget.child,
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _showFade ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    height: widget.fadeHeight,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          widget.fadeColor,
                          widget.fadeColor.withValues(alpha: 0.0),
                        ],
                      ),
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
}
