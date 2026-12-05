import 'dart:convert';
import 'dart:typed_data'; // <-- ADD THIS LINE
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'services/user_service.dart';
import 'personal_information_screen.dart';
import 'settings_screen.dart';
import 'medications_screen.dart';
import 'help_support_screen.dart';
import 'widgets/app_bottom_nav.dart';
import 'widgets/bottom_fade_scroll.dart';

// line no. 401 to get about us screen
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final UserService _userService = UserService();
  final ScrollController _scrollController = ScrollController();
  bool _isUploadingImage = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );

    if (pickedFile == null) return;

    // image_cropper drives its crop UI through native Android/iOS views,
    // so it doesn't work on the Flutter web target we use for quick dev
    // testing in Chrome. On web we skip straight to upload with the
    // original picked image; on a real device the person gets the full
    // pinch-to-zoom, drag-to-reposition circular crop screen.
    Uint8List? finalBytes;
    if (!kIsWeb) {
      final CroppedFile? cropped = await ImageCropper().cropImage(
        sourcePath: pickedFile.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        compressQuality: 80,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Adjust Photo',
            toolbarColor: const Color(0xFF0F172A),
            toolbarWidgetColor: Colors.white,
            activeControlsWidgetColor: const Color(0xFF0082FB),
            cropStyle: CropStyle.circle,
            aspectRatioPresets: const [CropAspectRatioPreset.square],
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
            hideBottomControls: false,
          ),
          IOSUiSettings(
            title: 'Adjust Photo',
            cropStyle: CropStyle.circle,
            aspectRatioPresets: const [CropAspectRatioPreset.square],
            aspectRatioLockEnabled: true,
            resetAspectRatioEnabled: false,
          ),
        ],
      );
      if (cropped == null) return; // user backed out of the crop screen
      finalBytes = await cropped.readAsBytes();
    } else {
      finalBytes = await pickedFile.readAsBytes();
    }

    setState(() => _isUploadingImage = true);
    try {
      await _userService.saveProfileImageBase64(finalBytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF10B981),
            content: Text("Profile picture updated!"),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFEF4444),
            content: Text("Failed to update picture: ${e.toString()}"),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Color(0xFFEF4444)),
            SizedBox(width: 10),
            Text(
              "Logout",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ],
        ),
        content: const Text(
          "Are you sure you want to log out of your CardioCare AI account?",
          style: TextStyle(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                Text("Cancel", style: TextStyle(color: Colors.grey.shade700)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pushReplacementNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text("Logout",
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F172A);
    const Color surfaceBg = Color(0xFFF8FAFC);
    const Color primaryBlue = Color(0xFF0082FB);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BottomFadeScroll(
        fadeColor: surfaceBg,
        child: SingleChildScrollView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // -------------------------------------------------------------
            // 1. TOP CURVED PROFILE HERO HEADER
            // -------------------------------------------------------------
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(
                  top: 50, bottom: 32, left: 20, right: 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF0A4D68),
                    Color(0xFF088395),
                    Color(0xFF051923),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(36),
                  bottomRight: Radius.circular(36),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x280A4D68),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Title Row
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'My Profile',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Avatar with Edit Button
                  // Avatar with Edit Button
                  StreamBuilder<UserModel?>(
                    stream: _userService.currentUserStream,
                    builder: (context, snapshot) {
                      final String? base64Img = snapshot.data?.profileBase64;
                      final Uint8List? imageBytes =
                          (base64Img != null && base64Img.isNotEmpty)
                              ? base64Decode(base64Img)
                              : null;

                      return GestureDetector(
                        onTap: _isUploadingImage ? null : _pickAndUploadImage,
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF00E5FF)
                                      .withValues(alpha: 0.6),
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: 46,
                                backgroundColor: Colors.white,
                                backgroundImage: imageBytes != null
                                    ? MemoryImage(imageBytes)
                                    : null,
                                child: _isUploadingImage
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2.5),
                                      )
                                    : (imageBytes == null
                                        ? const Icon(
                                            Icons.person_rounded,
                                            size: 54,
                                            color: Color(0xFF0A4D68),
                                          )
                                        : null),
                              ),
                            ),
                            Positioned(
                              right: 2,
                              bottom: 2,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00E5FF),
                                  shape: BoxShape.circle,
                                  border:
                                      Border.all(color: Colors.white, width: 2),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 14,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  // User Info
                  StreamBuilder<UserModel?>(
                    stream: _userService.currentUserStream,
                    builder: (context, snapshot) {
                      final name = snapshot.data?.fullName ?? 'User';
                      final email = snapshot.data?.email ?? 'Loading...';

                      return Column(
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            email,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.white.withValues(alpha: 0.8),
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),

                  // Status Chip
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_user_rounded,
                            color: Color(0xFF00E5FF), size: 13),
                        SizedBox(width: 5),
                        Text(
                          "Verified Patient",
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // -------------------------------------------------------------
            // 2. PROFILE MENU OPTIONS
            // -------------------------------------------------------------
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildMenuItem(
                      icon: Icons.person_outline_rounded,
                      iconColor: const Color(0xFF0284C7),
                      iconBg: const Color(0xFFE0F2FE),
                      iconAsset: 'assets/images/personal_info_icon.png',
                      title: 'Personal Information',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const PersonalInformationScreen(),
                          ),
                        );
                      },
                    ),
                    _buildDivider(),
                    _buildMenuItem(
                      icon: Icons.assignment_outlined,
                      iconColor: const Color(0xFF0D9488),
                      iconBg: const Color(0xFFE6FFFA),
                      iconAsset: 'assets/images/medical_history_icon.png',
                      title: 'Medical History',
                      onTap: () =>
                          Navigator.pushReplacementNamed(context, '/history'),
                    ),
                    _buildDivider(),
                    _buildMenuItem(
                      icon: Icons.medication_outlined,
                      iconColor: const Color(0xFF00A3B5),
                      iconBg: const Color(0xFFE0F7FA),
                      iconAsset: 'assets/images/medications_icon.png',
                      title: 'Medications',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const MedicationsScreen()),
                        );
                      },
                    ),
                    _buildDivider(),
                    _buildMenuItem(
                      icon: Icons.settings_outlined,
                      iconColor: const Color(0xFF64748B),
                      iconBg: const Color(0xFFF1F5F9),
                      iconAsset: 'assets/images/settings_icon.png',
                      title: 'Settings',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const SettingsScreen()),
                        );
                      },
                    ),
                    _buildDivider(),
                    _buildMenuItem(
                      icon: Icons.help_outline_rounded,
                      iconColor: const Color(0xFFD97706),
                      iconBg: const Color(0xFFFFFBEB),
                      iconAsset: 'assets/images/help_support_icon.png',
                      title: 'Help & Support',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const HelpSupportScreen()),
                        );
                      },
                    ),
                    _buildDivider(),
                    _buildMenuItem(
                      icon: Icons.info_outline_rounded,
                      iconColor: const Color(0xFF2563EB),
                      iconBg: const Color(0xFFEFF6FF),
                      iconAsset: 'assets/images/about_us_icon.png',
                      title: 'About Us',
                      onTap: () {
                        // TODO: Temporarily disabled -- fix later
                       // Navigator.push(
                        //   context,
                        //  MaterialPageRoute(builder: (context) => const AboutUsScreen()),
                        // );
                      },
                    ),
                    _buildDivider(),
                    _buildMenuItem(
                      icon: Icons.logout_rounded,
                      iconColor: const Color(0xFFEF4444),
                      iconBg: const Color(0xFFFEE2E2),
                      iconAsset: 'assets/images/logout_icon.png',
                      title: 'Logout',
                      isDestructive: true,
                      onTap: () => _showLogoutDialog(context),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 25),
          ],
        ),
      ),
      ),

      // -------------------------------------------------------------
      // 3. BOTTOM NAVIGATION BAR
      // -------------------------------------------------------------
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 4),
    );
  }

  // -------------------------------------------------------------
  // 🧱 HELPER WIDGETS
  // -------------------------------------------------------------

  Widget _buildMenuItem({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
    String? iconAsset,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(8),
                child: iconAsset == null
                    ? Icon(icon, color: iconColor, size: 20)
                    : Image.asset(
                        iconAsset,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          // Falls back to the Material icon if the flat
                          // icon file hasn't been dropped into assets/images
                          // yet, so this row never breaks over a missing file.
                          return Icon(icon, color: iconColor, size: 20);
                        },
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight:
                        isDestructive ? FontWeight.bold : FontWeight.w600,
                    color: isDestructive
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF0F172A),
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: isDestructive
                    ? const Color(0xFFEF4444).withValues(alpha: 0.6)
                    : Colors.grey.shade400,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(
      height: 1,
      thickness: 1,
      color: Colors.grey.shade100,
      indent: 64,
      endIndent: 16,
    );
  }
}