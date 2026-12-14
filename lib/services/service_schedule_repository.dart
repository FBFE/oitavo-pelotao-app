import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service_schedule.dart';
import '../models/team_member.dart';

class ServiceScheduleRepository {
  ServiceScheduleRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchSchedule(
    String teamId,
    String dateKey,
  ) {
    return _firestore
        .collection('teams')
        .doc(teamId)
        .collection('schedules')
        .doc(dateKey)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchSchedules(String teamId) {
    return _firestore
        .collection('teams')
        .doc(teamId)
        .collection('schedules')
        .orderBy('dateKey', descending: true)
        .limit(60)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchMembers() {
    return _firestore.collection('directory').snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchTeam(String teamId) {
    return _firestore.collection('teams').doc(teamId).snapshots();
  }

  Future<ServiceSchedule?> findPreviousSchedule(
    String teamId,
    String dateKey,
  ) async {
    final snapshot = await _firestore
        .collection('teams')
        .doc(teamId)
        .collection('schedules')
        .where('dateKey', isLessThan: dateKey)
        .orderBy('dateKey', descending: true)
        .limit(30)
        .get();
    if (snapshot.docs.isEmpty) return null;
    return ServiceSchedule.fromDocument(snapshot.docs.first);
  }

  Future<void> saveSchedule({
    required String teamId,
    required String currentUserId,
    required ServiceSchedule schedule,
  }) async {
    if (isServiceScheduleExpired(schedule.dateKey)) {
      throw StateError('O turno terminou. Esta escala não pode mais ser editada.');
    }

    final teamRef = _firestore.collection('teams').doc(teamId);
    final scheduleRef = teamRef.collection('schedules').doc(schedule.dateKey);

    await _firestore.runTransaction((transaction) async {
      final teamSnapshot = await transaction.get(teamRef);
      final scheduleSnapshot = await transaction.get(scheduleRef);
      if (teamSnapshot.data()?['leaderUid'] != currentUserId) {
        throw StateError('Somente o P1 atual pode salvar a escala.');
      }

      final existingData = scheduleSnapshot.data();
      transaction.set(scheduleRef, {
        ...schedule.toMap(),
        'p1Uid': currentUserId,
        'createdAt': existingData?['createdAt'] ?? FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Map<String, TeamMember> membersByUid(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    return {
      for (final document in snapshot.docs)
        document.id: TeamMember.fromDocument(document),
    };
  }
}
