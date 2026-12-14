import 'package:cloud_firestore/cloud_firestore.dart';

enum LeadershipSection { sheriff, deputy, specific }

enum LeadershipDutyStatus { toDo, inProgress, done }

extension LeadershipDutyStatusLabel on LeadershipDutyStatus {
  String get label => switch (this) {
    LeadershipDutyStatus.toDo => 'A fazer',
    LeadershipDutyStatus.inProgress => 'Em andamento',
    LeadershipDutyStatus.done => 'Feito',
  };
}

class LeadershipPositions {
  const LeadershipPositions({this.sheriffUid, this.deputyUid});

  final String? sheriffUid;
  final String? deputyUid;

  factory LeadershipPositions.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (data == null) return const LeadershipPositions();
    final sheriffUid = data['sheriffUid'];
    final deputyUid = data['deputyUid'];
    if ((sheriffUid != null && sheriffUid is! String) ||
        (deputyUid != null && deputyUid is! String)) {
      throw const FormatException('cargos do xerife estão inválidos');
    }
    return LeadershipPositions(
      sheriffUid: sheriffUid as String?,
      deputyUid: deputyUid as String?,
    );
  }
}

class LeadershipDuty {
  const LeadershipDuty({
    required this.id,
    required this.section,
    required this.title,
    required this.description,
    required this.assignedUid,
    required this.isStandard,
    required this.status,
  });

  final String id;
  final LeadershipSection section;
  final String title;
  final String description;
  final String? assignedUid;
  final bool isStandard;
  final LeadershipDutyStatus status;

  factory LeadershipDuty.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (data == null) {
      throw const FormatException('atribuição não encontrada');
    }
    final sectionValue = data['section'];
    final title = data['title'];
    final description = data['description'];
    final assignedUid = data['assignedUid'];
    final isStandard = data['isStandard'];
    final statusValue = data['status'];
    if (sectionValue is! String ||
        title is! String ||
        description is! String ||
        (assignedUid != null && assignedUid is! String) ||
        isStandard is! bool ||
        statusValue is! String) {
      throw const FormatException('atribuição está incompleta');
    }
    final section = LeadershipSection.values
        .where((value) => value.name == sectionValue)
        .firstOrNull;
    final status = LeadershipDutyStatus.values
        .where((value) => value.name == statusValue)
        .firstOrNull;
    if (section == null || status == null) {
      throw const FormatException('categoria ou estado da atribuição inválido');
    }
    return LeadershipDuty(
      id: document.id,
      section: section,
      title: title,
      description: description,
      assignedUid: assignedUid as String?,
      isStandard: isStandard,
      status: status,
    );
  }
}
