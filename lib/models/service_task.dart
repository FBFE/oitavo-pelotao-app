import 'package:cloud_firestore/cloud_firestore.dart';

enum ServiceTaskStatus {
  toDo('todo', 'A fazer'),
  inProgress('inProgress', 'Em andamento'),
  done('done', 'Feito');

  const ServiceTaskStatus(this.value, this.label);

  final String value;
  final String label;

  static ServiceTaskStatus fromValue(Object? value) {
    return ServiceTaskStatus.values.firstWhere(
      (status) => status.value == value,
      orElse: () => throw const FormatException('status da tarefa inválido'),
    );
  }
}

class ServiceTaskTemplate {
  const ServiceTaskTemplate({required this.id, required this.title});

  final String id;
  final String title;

  factory ServiceTaskTemplate.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final title = document.data()?['title'];
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException('modelo de tarefa inválido');
    }
    return ServiceTaskTemplate(id: document.id, title: title);
  }
}

class ServiceChecklistTask {
  const ServiceChecklistTask({
    required this.id,
    required this.title,
    required this.assignedUids,
    required this.status,
  });

  final String id;
  final String title;
  final List<String> assignedUids;
  final ServiceTaskStatus status;

  factory ServiceChecklistTask.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final templateId = data?['templateId'];
    final title = data?['title'];
    final assignedUids = data?['assignedUids'];
    if (templateId is! String || title is! String || assignedUids is! List) {
      throw const FormatException('tarefa da escala inválida');
    }
    return ServiceChecklistTask(
      id: templateId,
      title: title,
      assignedUids: assignedUids.cast<String>(),
      status: ServiceTaskStatus.fromValue(data?['status']),
    );
  }
}
