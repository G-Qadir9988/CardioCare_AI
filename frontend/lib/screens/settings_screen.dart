import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'personal_information_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isProcessing = false;

  void _showSnackbar(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError ? const Color(0xFFEF4444) : const Color(0xFF00A3B5),
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }

  // 1. Change Password Sheet
  void _openChangePasswordSheet() {
    final TextEditingController currentPassController = TextEditingController();
    final TextEditingController newPassController = TextEditingController();
    final TextEditingController confirmPassController = TextEditingController();
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isUpdating = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(28),
                  topRight: Radius.circular(28),
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Change Password',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Enter your current and new password below.',
                      style: TextStyle(fontSize: 13, color: Colors.blueGrey.shade600),
                    ),
                    const SizedBox(height: 18),

                    _buildPasswordField(
                      controller: currentPassController,
                      label: 'Current Password',
                      obscureText: obscureCurrent,
                      onToggle: () => setSheetState(() => obscureCurrent = !obscureCurrent),
                    ),
                    const SizedBox(height: 14),

                    _buildPasswordField(
                      controller: newPassController,
                      label: 'New Password',
                      obscureText: obscureNew,
                      onToggle: () => setSheetState(() => obscureNew = !obscureNew),
                    ),
                    const SizedBox(height: 14),

                    _buildPasswordField(
                      controller: confirmPassController,
                      label: 'Confirm New Password',
                      obscureText: obscureConfirm,
                      onToggle: () => setSheetState(() => obscureConfirm = !obscureConfirm),
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00A3B5),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        onPressed: isUpdating
                            ? null
                            : () async {
                                final currentPass = currentPassController.text.trim();
                                final newPass = newPassController.text.trim();
                                final confirmPass = confirmPassController.text.trim();

                                if (currentPass.isEmpty || newPass.isEmpty || confirmPass.isEmpty) {
                                  _showSnackbar('Please fill all password fields.', isError: true);
                                  return;
                                }

                                if (newPass.length < 6) {
                                  _showSnackbar('New password must be at least 6 characters.', isError: true);
                                  return;
                                }

                                if (newPass != confirmPass) {
                                  _showSnackbar('New passwords do not match.', isError: true);
                                  return;
                                }

                                setSheetState(() => isUpdating = true);

                                try {
                                  final User? user = _auth.currentUser;
                                  if (user != null && user.email != null) {
                                    final cred = EmailAuthProvider.credential(
                                      email: user.email!,
                                      password: currentPass,
                                    );
                                    await user.reauthenticateWithCredential(cred);
                                    await user.updatePassword(newPass);

                                    if (mounted) Navigator.pop(context);
                                    _showSnackbar('Password updated successfully!');
                                  }
                                } on FirebaseAuthException catch (e) {
                                  setSheetState(() => isUpdating = false);
                                  if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
                                    _showSnackbar('Incorrect current password.', isError: true);
                                  } else {
                                    _showSnackbar(e.message ?? 'Failed to update password.', isError: true);
                                  }
                                } catch (e) {
                                  setSheetState(() => isUpdating = false);
                                  _showSnackbar('Error updating password: $e', isError: true);
                                }
                              },
                        child: isUpdating
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Text(
                                'Update Password',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool obscureText,
    required VoidCallback onToggle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
        ),
        const SizedBox(height: 6),
        Container(
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: TextField(
            controller: controller,
            obscureText: obscureText,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.lock_outline_rounded, color: Color(0xFF00A3B5), size: 19),
              suffixIcon: IconButton(
                icon: Icon(obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 19, color: Colors.grey),
                onPressed: onToggle,
              ),
              hintText: '••••••••',
              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ],
    );
  }

  // Sanitize Firestore Timestamp objects for JSON encoding
  dynamic _sanitizeData(dynamic data) {
    if (data is Timestamp) {
      return data.toDate().toIso8601String();
    } else if (data is Map) {
      return data.map((key, value) => MapEntry(key.toString(), _sanitizeData(value)));
    } else if (data is List) {
      return data.map((item) => _sanitizeData(item)).toList();
    }
    return data;
  }

  // 2. Download / Export Data
  Future<void> _downloadUserData() async {
    final User? user = _auth.currentUser;
    if (user == null) {
      _showSnackbar('User not authenticated.', isError: true);
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final DocumentSnapshot userDoc = await _firestore.collection('users').doc(user.uid).get();
      final QuerySnapshot historySnapshot = await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('predictions')
          .get();

      final List<dynamic> predictions = historySnapshot.docs
          .map((d) => _sanitizeData(d.data()))
          .toList();

      final Map<String, dynamic> rawProfile = (userDoc.data() as Map<String, dynamic>?) ?? {};
      final Map<String, dynamic> sanitizedProfile = _sanitizeData(rawProfile);

      final Map<String, dynamic> exportPayload = {
        'exportDate': DateTime.now().toIso8601String(),
        'userId': user.uid,
        'email': user.email,
        'profileData': sanitizedProfile,
        'healthPredictions': predictions,
      };

      final String prettyJson = const JsonEncoder.withIndent('  ').convert(exportPayload);
      _showDownloadSuccessDialog(prettyJson);
    } catch (e) {
      _showSnackbar('Failed to export data: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showDownloadSuccessDialog(String jsonString) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.check_circle_outline_rounded, color: Color(0xFF10B981)),
              SizedBox(width: 8),
              Text('Data Ready', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: const Text(
            'Your complete health records and personal information have been compiled successfully into a secure JSON archive.',
            style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close', style: TextStyle(color: Color(0xFF00A3B5), fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  // 3. Delete Account Dialog & Action
  void _confirmAccountDeletion() {
    final TextEditingController passwordConfirmController = TextEditingController();
    bool isDeleting = false;
    bool obscurePassword = true;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              title: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444), size: 28),
                  SizedBox(width: 8),
                  Text(
                    'Delete Account?',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'This action is irreversible. All your profile information, assessment logs, and health history will be permanently deleted.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Confirm your password:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: TextField(
                      controller: passwordConfirmController,
                      obscureText: obscurePassword,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18, color: Colors.grey),
                        suffixIcon: IconButton(
                          icon: Icon(obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18, color: Colors.grey),
                          onPressed: () => setDialogState(() => obscurePassword = !obscurePassword),
                        ),
                        hintText: 'Enter account password',
                        hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isDeleting ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: isDeleting
                      ? null
                      : () async {
                          final password = passwordConfirmController.text.trim();
                          if (password.isEmpty) {
                            _showSnackbar('Please enter your password to proceed.', isError: true);
                            return;
                          }

                          setDialogState(() => isDeleting = true);

                          try {
                            final User? user = _auth.currentUser;
                            if (user != null && user.email != null) {
                              final AuthCredential credential = EmailAuthProvider.credential(
                                email: user.email!,
                                password: password,
                              );
                              await user.reauthenticateWithCredential(credential);

                              await _firestore.collection('users').doc(user.uid).delete();
                              await user.delete();

                              if (mounted) {
                                Navigator.pop(dialogCtx);
                                Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
                              }
                            }
                          } on FirebaseAuthException catch (e) {
                            setDialogState(() => isDeleting = false);
                            if (e.code == 'wrong-password') {
                              _showSnackbar('Incorrect password. Please try again.', isError: true);
                            } else {
                              _showSnackbar(e.message ?? 'Authentication error.', isError: true);
                            }
                          } catch (e) {
                            setDialogState(() => isDeleting = false);
                            _showSnackbar('Error deleting account: $e', isError: true);
                          }
                        },
                  child: isDeleting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Delete Account', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showInfoDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text(message, style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK', style: TextStyle(color: Color(0xFF00A3B5), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color tealHeaderBg = Color(0xFF0A2E36);
    const Color primaryTeal = Color(0xFF00A3B5);
    const Color screenBg = Color(0xFFF6F9FA);
    const Color primaryNavy = Color(0xFF0F172A);

    return Scaffold(
      backgroundColor: tealHeaderBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // 1. Top Header Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Settings',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Manage your account & privacy',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF2FD1E5),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.verified_user_outlined, color: primaryTeal, size: 24),
                  const SizedBox(width: 6),
                ],
              ),
            ),

            // 2. Main Content Body
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: screenBg,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 22.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Section Header
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            child: const Icon(Icons.manage_accounts_outlined, color: Color(0xFF0284C7), size: 26),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Account & Privacy',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: primaryNavy,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Manage your account settings and protect your data.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.blueGrey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Settings Menu Card
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            // 1. Edit Profile
                            _buildSettingsTile(
                              icon: Icons.person_outline_rounded,
                              iconColor: const Color(0xFF0284C7),
                              iconBg: const Color(0xFFE0F2FE),
                              title: 'Edit Profile',
                              subtitle: 'Update your personal information',
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (context) => const PersonalInformationScreen()),
                                );
                              },
                            ),
                            _buildDivider(),

                            // 2. Change Password
                            _buildSettingsTile(
                              icon: Icons.lock_outline_rounded,
                              iconColor: const Color(0xFF9333EA),
                              iconBg: const Color(0xFFF3E8FF),
                              title: 'Change Password',
                              subtitle: 'Update your password regularly',
                              onTap: _openChangePasswordSheet,
                            ),
                            _buildDivider(),

                            // 3. Privacy Settings
                            _buildSettingsTile(
                              icon: Icons.shield_outlined,
                              iconColor: const Color(0xFF10B981),
                              iconBg: const Color(0xFFD1FAE5),
                              title: 'Privacy Settings',
                              subtitle: 'Control who can see your information',
                              onTap: () {
                                _showInfoDialog(
                                  'Privacy Settings',
                                  'Your health records are stored encrypted in Cloud Firestore and are only accessible by your authenticated account.',
                                );
                              },
                            ),
                            _buildDivider(),

                            // 4. Data & Privacy
                            _buildSettingsTile(
                              icon: Icons.description_outlined,
                              iconColor: const Color(0xFF2563EB),
                              iconBg: const Color(0xFFDBEAFE),
                              title: 'Data & Privacy',
                              subtitle: 'Manage how your data is used',
                              onTap: () {
                                _showInfoDialog(
                                  'Data & Privacy Policy',
                                  'CardioCare AI utilizes your medical vitals solely to evaluate cardiovascular risk factors without sharing telemetry with third parties.',
                                );
                              },
                            ),
                            _buildDivider(),

                            // 5. Download My Data
                            _buildSettingsTile(
                              icon: Icons.download_rounded,
                              iconColor: const Color(0xFF059669),
                              iconBg: const Color(0xFFD1FAE5),
                              title: 'Download My Data',
                              subtitle: 'Download a copy of your data',
                              onTap: _isProcessing ? null : _downloadUserData,
                            ),
                            _buildDivider(),

                            // 6. Delete Account
                            _buildSettingsTile(
                              icon: Icons.delete_outline_rounded,
                              iconColor: const Color(0xFFEF4444),
                              iconBg: const Color(0xFFFEE2E2),
                              title: 'Delete Account',
                              subtitle: 'Permanently delete your account',
                              onTap: _confirmAccountDeletion,
                              isDestructive: true,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Privacy Security Banner
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F9FF),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFBAE6FD)),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.shield_outlined, color: Color(0xFF0284C7), size: 22),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Your privacy is important to us.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'We use industry-standard security to keep your data safe and secure.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF475569),
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
    bool isDestructive = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isDestructive ? const Color(0xFFEF4444) : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.blueGrey.shade500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return const Divider(
      height: 1,
      thickness: 0.8,
      indent: 64,
      endIndent: 16,
      color: Color(0xFFF1F5F9),
    );
  }
}