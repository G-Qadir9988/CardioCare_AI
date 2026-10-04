import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Full-screen player for a video bundled inside the app (an asset), used
/// so critical clips like CPR steps are watchable even with zero internet
/// connection -- unlike the online tutorials, which open in the YouTube
/// app via a URL.
///
/// Usage:
/// ```dart
/// Navigator.push(
///   context,
///   MaterialPageRoute(
///     builder: (_) => const OfflineVideoPlayerScreen(
///       title: 'How to Perform CPR',
///       assetPath: 'assets/videos/cpr_emergency_offline.mp4',
///     ),
///   ),
/// );
/// ```
class OfflineVideoPlayerScreen extends StatefulWidget {
  final String title;
  final String assetPath;

  const OfflineVideoPlayerScreen({
    super.key,
    required this.title,
    required this.assetPath,
  });

  @override
  State<OfflineVideoPlayerScreen> createState() => _OfflineVideoPlayerScreenState();
}

class _OfflineVideoPlayerScreenState extends State<OfflineVideoPlayerScreen> {
  VideoPlayerController? _controller;
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    final controller = VideoPlayerController.asset(widget.assetPath);
    try {
      await controller.initialize();
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _isLoading = false;
      });
      controller.play();
      controller.setLooping(false);
    } catch (e) {
      // Missing/corrupt asset, unsupported codec, etc. -- fail gracefully
      // instead of crashing the screen.
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F2042);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: primaryNavy,
        foregroundColor: Colors.white,
        title: Text(widget.title, style: const TextStyle(fontSize: 16)),
      ),
      body: Center(
        child: _hasError
            ? _buildErrorState()
            : _isLoading
                ? const CircularProgressIndicator(color: Colors.white)
                : _buildPlayer(),
      ),
    );
  }

  Widget _buildErrorState() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.white54, size: 48),
          const SizedBox(height: 12),
          const Text(
            "Couldn't load this offline video.",
            style: TextStyle(color: Colors.white70, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            widget.assetPath,
            style: const TextStyle(color: Colors.white38, fontSize: 11),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildPlayer() {
    final controller = _controller!;
    return AspectRatio(
      aspectRatio: controller.value.aspectRatio,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          VideoPlayer(controller),
          _buildControlsOverlay(controller),
          VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            colors: const VideoProgressColors(
              playedColor: Color(0xFFDC2626),
              bufferedColor: Colors.white24,
              backgroundColor: Colors.white10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsOverlay(VideoPlayerController controller) {
    return GestureDetector(
      onTap: () {
        setState(() {
          controller.value.isPlaying ? controller.pause() : controller.play();
        });
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 150),
        child: controller.value.isPlaying
            ? const SizedBox.shrink()
            : Container(
                color: Colors.black26,
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 64,
                ),
              ),
      ),
    );
  }
}
