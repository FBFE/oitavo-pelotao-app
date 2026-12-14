import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service_schedule.dart';
import '../models/service_task.dart';

class ServiceTaskRepository {
  ServiceTaskRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  static const _defaultTasks = <String, String>{
    'wash_vehicles': 'Lavar as viaturas',
    'clean_instruction_room': 'Limpar a sala de instrução',
    'prepare_coffee': 'Fazer o café',
  };

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _templates =>
      _firestore.collection('serviceTaskTemplates');

  CollectionReference<Map<String, dynamic>> _checklist(
    String teamId,
    String dateKey,
  ) {
    return _firestore
        .collection('teams')
        .doc(teamId)
        .collection('schedules')
        .doc(dateKey)
        .collection('checklist');
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchTemplates() {
    return _templates.snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchChecklist(
    String teamId,
    String dateKey,
  ) {
    return _checklist(teamId, dateKey).snapshots();
  }

  Future<void> ensureDefaultTemplates({
    required String teamId,
    required String currentUserId,
  }) async {
    for (final entry in _defaultTasks.entries) {
      final templateRef = _templates.doc(entry.key);
      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(templateRef);
        if (!snapshot.exists) {
          transaction.set(templateRef, {
            'title': entry.value,
            'createdByUid': currentUserId,
            'createdByTeamId': teamId,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      });
    }
  }

  Future<void> createTemplate({
    required String teamId,
    required String currentUserId,
    required String dateKey,
    required String title,
  }) async {
    _ensureScheduleEditable(dateKey);
    final templateRef = _templates.doc();
    final cleanedTitle = title.trim();
    await templateRef.set({
      'title': cleanedTitle,
      'createdByUid': currentUserId,
      'createdByTeamId': teamId,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await ensureChecklistTask(
      teamId: teamId,
      dateKey: dateKey,
      template: ServiceTaskTemplate(id: templateRef.id, title: cleanedTitle),
    );
  }

  Future<void> ensureChecklistTask({
    required String teamId,
    required String dateKey,
    required ServiceTaskTemplate template,
  }) async {
    _ensureScheduleEditable(dateKey);
    final taskRef = _checklist(teamId, dateKey).doc(template.id);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(taskRef);
      if (!snapshot.exists) {
        transaction.set(taskRef, {
          'templateId': template.id,
          'title': template.title,
          'assignedUids': <String>[],
          'status': ServiceTaskStatus.toDo.value,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> updateAssignees({
    required String teamId,
    required String dateKey,
    required String taskId,
    required List<String> assignedUids,
  }) {
    _ensureScheduleEditable(dateKey);
    return _checklist(teamId, dateKey).doc(taskId).update({
      'assignedUids': assignedUids,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateStatus({
    required String teamId,
    required String dateKey,
    required String taskId,
    required ServiceTaskStatus status,
  }) {
    _ensureScheduleEditable(dateKey);
    return _checklist(teamId, dateKey).doc(taskId).update({
      'status': status.value,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  void _ensureScheduleEditable(String dateKey) {
    if (isServiceScheduleExpired(dateKey)) {
      throw StateError('O turno terminou. O checklist não pode mais ser editado.');
    }
  }
}
