import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service_schedule.dart';
import '../models/team_schedule_double.dart';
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

  Stream<QuerySnapshot<Map<String, dynamic>>> watchTeamScheduleDoubles(
    String teamId,
  ) {
    return _firestore
        .collection('teams')
        .doc(teamId)
        .collection('scheduleDoubles')
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchTeamTemporaryMembers(
    String teamId,
  ) {
    return _firestore
        .collection('teams')
        .doc(teamId)
        .collection('temporaryScheduleMembers')
        .snapshots();
  }

  List<TemporaryScheduleMember> teamTemporaryMembers(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    return snapshot.docs
        .map((document) => TemporaryScheduleMember.fromMap(document.data()))
        .toList()
      ..sort((a, b) => a.qra.compareTo(b.qra));
  }

  Future<TemporaryScheduleMember> addTeamTemporaryMember({
    required String teamId,
    required TemporaryScheduleMember member,
  }) async {
    final document = _firestore
        .collection('teams')
        .doc(teamId)
        .collection('temporaryScheduleMembers')
        .doc();
    final savedMember = TemporaryScheduleMember(
      id: document.id,
      fullName: member.fullName,
      qra: member.qra,
    );
    await document.set(savedMember.toMap());
    return savedMember;
  }

  Future<void> removeTeamTemporaryMember({
    required String teamId,
    required String memberId,
  }) {
    return _firestore
        .collection('teams')
        .doc(teamId)
        .collection('temporaryScheduleMembers')
        .doc(memberId)
        .delete();
  }

  Future<void> addTeamScheduleDouble({
    required String teamId,
    required String currentUserId,
    required List<String> memberUids,
  }) async {
    if (memberUids.length != 2 ||
        memberUids[0] == memberUids[1] ||
        memberUids.any((uid) => uid.isEmpty)) {
      throw ArgumentError.value(memberUids, 'memberUids', 'Dupla inválida.');
    }
    await _firestore
        .collection('teams')
        .doc(teamId)
        .collection('scheduleDoubles')
        .add({
          'memberUids': memberUids,
          'createdByUid': currentUserId,
          'createdAt': FieldValue.serverTimestamp(),
        });
  }

  Future<void> removeTeamScheduleDouble({
    required String teamId,
    required String doubleId,
  }) {
    return _firestore
        .collection('teams')
        .doc(teamId)
        .collection('scheduleDoubles')
        .doc(doubleId)
        .delete();
  }

  List<TeamScheduleDouble> teamScheduleDoubles(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    return snapshot.docs
        .map(
          (document) =>
              TeamScheduleDouble.fromMap(document.id, document.data()),
        )
        .toList();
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
      throw StateError(
        'O turno terminou. Esta escala não pode mais ser editada.',
      );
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

  Future<void> deleteSchedule({
    required String teamId,
    required String currentUserId,
    required String dateKey,
  }) async {
    final scheduleRef = _firestore
        .collection('teams')
        .doc(teamId)
        .collection('schedules')
        .doc(dateKey);
    final scheduleSnapshot = await scheduleRef.get();
    if (!scheduleSnapshot.exists) {
      throw StateError('Esta escala já foi excluída.');
    }
    if (scheduleSnapshot.data()?['p1Uid'] != currentUserId) {
      throw StateError(
        'Somente o P1 responsável por esta escala pode excluí-la.',
      );
    }

    final checklist = scheduleRef.collection('checklist');
    while (true) {
      final tasks = await checklist.limit(5).get();
      if (tasks.docs.isEmpty) break;
      final batch = _firestore.batch();
      for (final task in tasks.docs) {
        batch.delete(task.reference);
      }
      await batch.commit();
    }
    await scheduleRef.delete();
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
