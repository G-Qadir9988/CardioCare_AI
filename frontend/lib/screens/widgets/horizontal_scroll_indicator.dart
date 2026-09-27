import 'package:flutter/material.dart';

/// A slim, centered "track + thumb" bar meant to sit just below a
/// horizontally scrolling row (e.g. a video carousel), hinting that more
/// content sits off to the side and showing roughly how far the user has
/// scrolled -- similar in spirit to [BottomFadeScroll] but for the
/// horizontal axis.
///
/// Usage -- give the row's ListView/SingleChildScrollView the same
/// [controller], then place this widget directly beneath it:
/// ```dart
/// final _videoScrollController = ScrollController();
/// ...
/// ListView.separated(
///   controller: _videoScrollController,
///   scrollDirection: Axis.horizontal,
///   ...
/// ),
/// const SizedBox(height: 10),
/// HorizontalScrollIndicator(controller: _videoScrollController),
/// ```
///
/// The indicator hides itself automatically if the content doesn't
/// overflow (nothing to scroll), and the thumb's width/position track the
/// viewport-to-content ratio and current scroll offset, like a native
/// scrollbar.
class HorizontalScrollIndicator extends StatefulWidget {
  final ScrollController controller;
  final Color trackColor;
  final Color thumbColor;
  final double height;
  final double width;

  const HorizontalScrollIndicator({
    super.key,
    required this.controller,
    this.trackColor = const Color(0xFFE2E8F0),
    this.thumbColor = const Color(0xFFDC2626),
    this.height = 4,
    this.width = 64,
  });

  @override
  State<HorizontalScrollIndicator> createState() =>
      _HorizontalScrollIndicatorState();
}

class _HorizontalScrollIndicatorState extends State<HorizontalScrollIndicator> {
  double _progress = 0.0; // 0..1, how far scrolled
  double _thumbFraction = 1.0; // 1.0 == no overflow, indicator hidden

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
    // Content (and therefore maxScrollExtent) isn't measured until after
    // the first frame, so run one extra check once layout settles.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!widget.controller.hasClients) return;
    final position = widget.controller.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) {
      if (_thumbFraction != 1.0 || _progress != 0.0) {
        setState(() {
          _thumbFraction = 1.0;
          _progress = 0.0;
        });
      }
      return;
    }
    final viewport = position.viewportDimension;
    final totalExtent = viewport + position.maxScrollExtent;
    final thumbFraction = (viewport / totalExtent).clamp(0.15, 1.0);
    final progress = (position.pixels / position.maxScrollExtent).clamp(0.0, 1.0);
    if (thumbFraction == _thumbFraction && progress == _progress) return;
    setState(() {
      _thumbFraction = thumbFraction;
      _progress = progress;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_thumbFraction >= 1.0) return const SizedBox.shrink();
    return Center(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: widget.trackColor,
                borderRadius: BorderRadius.circular(widget.height / 2),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final trackWidth = constraints.maxWidth;
                final thumbWidth = trackWidth * _thumbFraction;
                final thumbLeft = (trackWidth - thumbWidth) * _progress;
                return Stack(
                  children: [
                    Positioned(
                      left: thumbLeft,
                      child: Container(
                        width: thumbWidth,
                        height: widget.height,
                        decoration: BoxDecoration(
                          color: widget.thumbColor,
                          borderRadius: BorderRadius.circular(widget.height / 2),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
