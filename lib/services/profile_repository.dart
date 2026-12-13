import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/team_member.dart';
import '../models/user_profile.dart';

class ProfileRepository {
  ProfileRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchProfile(String uid) {
    return _firestore.collection('users').doc(uid).snapshots();
  }

  Future<void> createProfile(UserProfile profile, String teamId) async {
    final userRef = _firestore.collection('users').doc(profile.uid);
    final cpfRef = _firestore.collection('cpfIndex').doc(profile.cpf);
    final directoryRef = _firestore.collection('directory').doc(profile.uid);
    final batch = _firestore.batch()
      ..set(userRef, profile.toMap())
      ..set(cpfRef, {'uid': profile.uid})
      ..set(
        directoryRef,
        TeamMember(
          uid: profile.uid,
          fullName: profile.fullName,
          qra: profile.qra,
          teamId: teamId,
        ).toMap(),
      );

    await batch.commit();
  }
}
