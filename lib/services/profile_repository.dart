import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile.dart';

class ProfileRepository {
  ProfileRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchProfile(String uid) {
    return _firestore.collection('users').doc(uid).snapshots();
  }

  Future<void> createProfile(UserProfile profile) async {
    final userRef = _firestore.collection('users').doc(profile.uid);
    final cpfRef = _firestore.collection('cpfIndex').doc(profile.cpf);
    final batch = _firestore.batch()
      ..set(userRef, profile.toMap())
      ..set(cpfRef, {'uid': profile.uid});

    await batch.commit();
  }
}
