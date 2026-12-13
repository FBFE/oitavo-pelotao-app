import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/team_member.dart';
import '../models/user_profile.dart';

class TeamRepository {
  TeamRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<QuerySnapshot<Map<String, dynamic>>> watchMembers() {
    return _firestore.collection('directory').snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchTeams() {
    return _firestore.collection('teams').snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchMember(String uid) {
    return _firestore.collection('directory').doc(uid).snapshots();
  }

  Future<void> changeTeam(UserProfile profile, String teamId) async {
    if (!serviceTeamNames.contains(teamId)) {
      throw ArgumentError.value(teamId, 'teamId', 'Equipe inválida.');
    }

    final memberRef = _firestore.collection('directory').doc(profile.uid);
    await _firestore.runTransaction((transaction) async {
      final memberSnapshot = await transaction.get(memberRef);
      final currentTeam = memberSnapshot.data()?['teamId'] as String?;

      if (currentTeam == teamId) {
        return;
      }

      DocumentReference<Map<String, dynamic>>? previousTeamRef;
      DocumentSnapshot<Map<String, dynamic>>? previousTeamSnapshot;
      if (currentTeam != null && serviceTeamNames.contains(currentTeam)) {
        previousTeamRef = _firestore.collection('teams').doc(currentTeam);
        previousTeamSnapshot = await transaction.get(previousTeamRef);
      }

      if (memberSnapshot.exists) {
        transaction.update(memberRef, {'teamId': teamId});
      } else {
        transaction.set(
          memberRef,
          TeamMember(
            uid: profile.uid,
            fullName: profile.fullName,
            qra: profile.qra,
            teamId: teamId,
          ).toMap(),
        );
      }

      if (previousTeamRef != null &&
          previousTeamSnapshot?.data()?['leaderUid'] == profile.uid) {
        transaction.update(previousTeamRef, {'leaderUid': null});
      }
    });
  }

  Future<void> assumeP1(String uid, String teamId) async {
    if (!serviceTeamNames.contains(teamId)) {
      throw ArgumentError.value(teamId, 'teamId', 'Equipe inválida.');
    }

    final memberRef = _firestore.collection('directory').doc(uid);
    final teamRef = _firestore.collection('teams').doc(teamId);
    await _firestore.runTransaction((transaction) async {
      final memberSnapshot = await transaction.get(memberRef);
      final teamSnapshot = await transaction.get(teamRef);
      if (memberSnapshot.data()?['teamId'] != teamId) {
        throw StateError('Você precisa fazer parte da equipe para assumir P1.');
      }
      if (teamSnapshot.data()?['leaderUid'] == uid) {
        return;
      }

      if (teamSnapshot.exists) {
        transaction.update(teamRef, {'leaderUid': uid});
      } else {
        transaction.set(teamRef, {'leaderUid': uid});
      }
    });
  }
}
