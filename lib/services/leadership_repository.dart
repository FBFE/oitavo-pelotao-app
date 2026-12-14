import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/leadership.dart';

class LeadershipRepository {
  LeadershipRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  static const _positionsDocumentId = 'positions';

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> get _positions =>
      _firestore.collection('leadership').doc(_positionsDocumentId);

  CollectionReference<Map<String, dynamic>> get _duties =>
      _positions.collection('duties');

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchPositions() =>
      _positions.snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchDuties() =>
      _duties.orderBy('createdAt').snapshots();

  Future<void> claimSheriff(String uid) async {
    await _firestore.runTransaction((transaction) async {
      final positionsSnapshot = await transaction.get(_positions);
      final memberSnapshot = await transaction.get(
        _firestore.collection('directory').doc(uid),
      );
      if (!memberSnapshot.exists) {
        throw StateError('Somente um integrante cadastrado pode assumir.');
      }
      if (positionsSnapshot.data()?['sheriffUid'] is String) {
        throw StateError('O cargo de Xerife já foi assumido.');
      }
      if (positionsSnapshot.exists) {
        transaction.update(_positions, {
          'sheriffUid': uid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        transaction.set(_positions, {
          'sheriffUid': uid,
          'deputyUid': null,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> transferSheriff({
    required String currentUserId,
    required String newUserId,
  }) async {
    await _firestore.runTransaction((transaction) async {
      final positionsSnapshot = await transaction.get(_positions);
      final memberSnapshot = await transaction.get(
        _firestore.collection('directory').doc(newUserId),
      );
      if (positionsSnapshot.data()?['sheriffUid'] != currentUserId) {
        throw StateError('Somente o Xerife atual pode transferir o cargo.');
      }
      if (!memberSnapshot.exists) {
        throw StateError('Selecione um integrante cadastrado.');
      }
      if (newUserId == currentUserId) {
        throw StateError('Selecione outra pessoa para transferir o cargo.');
      }
      transaction.update(_positions, {
        'sheriffUid': newUserId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> transferDeputy({
    required String currentUserId,
    required String newUserId,
  }) async {
    await _firestore.runTransaction((transaction) async {
      final positionsSnapshot = await transaction.get(_positions);
      final memberSnapshot = await transaction.get(
        _firestore.collection('directory').doc(newUserId),
      );
      final positions = LeadershipPositions.fromDocument(positionsSnapshot);
      if (positions.sheriffUid != currentUserId &&
          positions.deputyUid != currentUserId) {
        throw StateError(
          'Somente o Xerife ou o Subxerife atual pode transferir o cargo.',
        );
      }
      if (!memberSnapshot.exists) {
        throw StateError('Selecione um integrante cadastrado.');
      }
      if (newUserId == currentUserId) {
        throw StateError('Selecione outra pessoa para transferir o cargo.');
      }
      transaction.update(_positions, {
        'deputyUid': newUserId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<String> createDuty({
    required String createdByUid,
    required LeadershipSection section,
    required String title,
    required String description,
    required String? assignedUid,
    required bool isStandard,
  }) async {
    final duty = _duties.doc();
    await duty.set({
      'section': section.name,
      'title': title.trim(),
      'description': description.trim(),
      'assignedUid': assignedUid,
      'isStandard': section == LeadershipSection.specific ? false : isStandard,
      'status': LeadershipDutyStatus.toDo.name,
      'createdByUid': createdByUid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return duty.id;
  }

  Future<void> updateDuty({
    required String dutyId,
    required String title,
    required String description,
    required String? assignedUid,
    required bool isStandard,
  }) {
    return _duties.doc(dutyId).update({
      'title': title.trim(),
      'description': description.trim(),
      'assignedUid': assignedUid,
      'isStandard': isStandard,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateDutyStatus({
    required String dutyId,
    required LeadershipDutyStatus status,
  }) {
    return _duties.doc(dutyId).update({
      'status': status.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteDuty(String dutyId) => _duties.doc(dutyId).delete();
}
