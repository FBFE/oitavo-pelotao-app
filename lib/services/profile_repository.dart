import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile.dart';

class ProfileRepository {
  ProfileRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchProfile(String uid) {
    return _firestore.collection('users').doc(uid).snapshots();
  }

  Future<void> createProfile(UserProfile profile, [String? teamId]) async {
    final userRef = _firestore.collection('users').doc(profile.uid);
    await userRef.set(profile.toMap());
  }

  Future<void> updateEditableProfile({
    required UserProfile profile,
    required String fullName,
    required String phone,
  }) async {
    final normalizedName = fullName.trim().toUpperCase();
    final normalizedPhone = '+55${digitsOnly(phone)}';
    final userRef = _firestore.collection('users').doc(profile.uid);
    final directoryRef = _firestore.collection('directory').doc(profile.uid);

    await _firestore.runTransaction((transaction) async {
      final directorySnapshot = await transaction.get(directoryRef);

      transaction.update(userRef, {
        'fullName': normalizedName,
        'phone': normalizedPhone,
      });
      if (directorySnapshot.exists) {
        transaction.update(directoryRef, {'fullName': normalizedName});
      }
    });
  }
}
