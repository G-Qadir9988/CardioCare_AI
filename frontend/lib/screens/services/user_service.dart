import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final int age;
  final String gender;
  final String? profileBase64; // Stored Base64 image string

  UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.age,
    required this.gender,
    this.profileBase64,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      uid: id,
      fullName: map['fullName'] ?? 'User',
      email: map['email'] ?? '',
      age: map['age'] ?? 0,
      gender: map['gender'] ?? 'Not Specified',
      profileBase64: map['profileBase64'],
    );
  }
}

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<UserModel?> get currentUserStream {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(null);

    return _firestore.collection('users').doc(user.uid).snapshots().map((snapshot) {
      if (!snapshot.exists || snapshot.data() == null) return null;
      return UserModel.fromMap(snapshot.data()!, snapshot.id);
    });
  }

  // Convert image bytes to Base64 and save in Firestore (100% Free)
  Future<void> saveProfileImageBase64(Uint8List imageBytes) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final String base64String = base64Encode(imageBytes);

    await _firestore.collection('users').doc(user.uid).update({
      'profileBase64': base64String,
    });
  }
}