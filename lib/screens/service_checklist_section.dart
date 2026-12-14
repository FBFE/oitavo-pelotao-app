import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models/service_task.dart';
import '../models/team_member.dart';
import '../services/service_task_repository.dart';

class ServiceChecklistSection extends StatefulWidget {
  const ServiceChecklistSection({
    required this.teamId,
    required this.dateKey,
    required this.currentUserId,
    required this.isP1,
    required this.isScheduleSaved,
    required this.members,
    required this.membersByUid,
    this.isReadOnly = false,
    super.key,
  });

  final String teamId;
  final String dateKey;
  final String currentUserId;
  final bool isP1;
  final bool isScheduleSaved;
  final List<TeamMember> members;
  final Map<String, TeamMember> membersByUid;
  final bool isReadOnly;

  @override
  State<ServiceChecklistSection> createState() =>
      _ServiceChecklistSectionState();
}

class _ServiceChecklistSectionState extends State<ServiceChecklistSection> {
  final _repository = ServiceTaskRepository();
  final Set<String> _ensuredTemplateIds = {};
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _templatesStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _checklistStream;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _templatesSubscription;
  QuerySnapshot<Map<String, dynamic>>? _latestTemplates;
  bool _seedingDefaults = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _templatesStream = _repository.watchTemplates();
    _checklistStream = _repository.watchChecklist(
      widget.teamId,
      widget.dateKey,
    );
    _templatesSubscription = _templatesStream.listen(
      (snapshot) {
        _latestTemplates = snapshot;
        _syncChecklistForTemplates(snapshot.docs);
      },
      onError: (Object error) {
        if (mounted) {
          setState(
            () => _errorMessage = 'Não foi possível carregar tarefas: $error',
          );
        }
      },
    );
    _seedDefaultsIfNeeded();
  }

  @override
  void didUpdateWidget(covariant ServiceChecklistSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!oldWidget.isP1 && widget.isP1) ||
        (!oldWidget.isScheduleSaved && widget.isScheduleSaved)) {
      _seedDefaultsIfNeeded();
      final latestTemplates = _latestTemplates;
      if (latestTemplates != null) {
        _syncChecklistForTemplates(latestTemplates.docs);
      }
    }
  }

  @override
  void dispose() {
    _templatesSubscription?.cancel();
    super.dispose();
  }

  bool get _canManage =>
      widget.isP1 && widget.isScheduleSaved && !widget.isReadOnly;

  Future<void> _seedDefaultsIfNeeded() async {
    if (!_canManage || _seedingDefaults) return;
    _seedingDefaults = true;
    try {
      await _repository.ensureDefaultTemplates(
        teamId: widget.teamId,
        currentUserId: widget.currentUserId,
      );
      if (mounted) setState(() => _errorMessage = null);
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage =
              'Não foi possível carregar as tarefas padrão (${error.code}).',
        );
      }
    } finally {
      _seedingDefaults = false;
    }
  }

  Future<void> _syncChecklistForTemplates(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) async {
    if (!_canManage) return;
    for (final document in documents) {
      if (!_ensuredTemplateIds.add(document.id)) continue;
      try {
        final template = ServiceTaskTemplate.fromDocument(document);
        await _repository.ensureChecklistTask(
          teamId: widget.teamId,
          dateKey: widget.dateKey,
          template: template,
        );
      } on FirebaseException catch (error) {
        _ensuredTemplateIds.remove(document.id);
        if (mounted) {
          setState(
            () => _errorMessage =
                'Não foi possível criar uma tarefa padrão (${error.code}).',
          );
        }
      } on FormatException catch (error) {
        _ensuredTemplateIds.remove(document.id);
        if (mounted) setState(() => _errorMessage = error.message.toString());
      }
    }
  }

  Future<void> _createTemplate() async {
    if (widget.isReadOnly) return;
    final title = await showDialog<String>(
      context: context,
      builder: (context) => const _NewTaskTemplateDialog(),
    );
    if (title == null || !mounted) return;
    try {
      await _repository.createTemplate(
        teamId: widget.teamId,
        currentUserId: widget.currentUserId,
        dateKey: widget.dateKey,
        title: title,
      );
      if (mounted) {
        _showMessage('Tarefa padrão adicionada para todas as equipes.');
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível criar a tarefa (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    }
  }

  Future<void> _assign(ServiceChecklistTask task) async {
    if (widget.isReadOnly) return;
    final assignedUids = await showDialog<List<String>>(
      context: context,
      builder: (context) => _TaskAssigneesDialog(
        members: widget.members,
        selectedUids: task.assignedUids.toSet(),
      ),
    );
    if (assignedUids == null || !mounted) return;
    try {
      await _repository.updateAssignees(
        teamId: widget.teamId,
        dateKey: widget.dateKey,
        taskId: task.id,
        assignedUids: assignedUids,
      );
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível designar os integrantes (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    }
  }

  Future<void> _changeStatus(
    ServiceChecklistTask task,
    ServiceTaskStatus status,
  ) async {
    if (widget.isReadOnly) return;
    try {
      await _repository.updateStatus(
        teamId: widget.teamId,
        dateKey: widget.dateKey,
        taskId: task.id,
        status: status,
      );
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível atualizar a tarefa (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Checklist do P1 · início às 06:00',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tarefas padrão compartilhadas entre as equipes.',
                      ),
                    ],
                  ),
                ),
                if (_canManage)
                  IconButton.filledTonal(
                    tooltip: 'Criar tarefa padrão para todas as equipes',
                    onPressed: _createTemplate,
                    icon: const Icon(Icons.add),
                  ),
              ],
            ),
            if (!widget.isScheduleSaved) ...[
              const SizedBox(height: 12),
              const Text('Salve a escala para iniciar o checklist do turno.'),
            ] else ...[
              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _templatesStream,
                builder: (context, templateSnapshot) {
                  if (templateSnapshot.hasError) {
                    return Text(
                      'Erro ao carregar tarefas padrão: '
                      '${templateSnapshot.error}',
                    );
                  }
                  if (templateSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const LinearProgressIndicator();
                  }

                  return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _checklistStream,
                    builder: (context, taskSnapshot) {
                      if (taskSnapshot.hasError) {
                        return Text(
                          'Erro ao carregar o checklist: ${taskSnapshot.error}',
                        );
                      }
                      if (taskSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const LinearProgressIndicator();
                      }

                      late final List<ServiceChecklistTask> tasks;
                      try {
                        tasks =
                            taskSnapshot.data!.docs
                                .map(ServiceChecklistTask.fromDocument)
                                .toList()
                              ..sort(
                                (a, b) => a.title.toLowerCase().compareTo(
                                  b.title.toLowerCase(),
                                ),
                              );
                      } on FormatException catch (error) {
                        return Text(error.message.toString());
                      } on TypeError {
                        return const Text(
                          'Os dados de uma tarefa estão inválidos.',
                        );
                      }

                      if (tasks.isEmpty) {
                        return const Text(
                          'Carregando as tarefas padrão para esta escala…',
                        );
                      }
                      return Column(
                        children: [
                          for (final task in tasks)
                            _ChecklistTaskCard(
                              task: task,
                              currentUserId: widget.currentUserId,
                              canManage: _canManage,
                              isReadOnly: widget.isReadOnly,
                              membersByUid: widget.membersByUid,
                              onAssign: () => _assign(task),
                              onStatusChanged: (status) =>
                                  _changeStatus(task, status),
                            ),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChecklistTaskCard extends StatelessWidget {
  const _ChecklistTaskCard({
    required this.task,
    required this.currentUserId,
    required this.canManage,
    required this.isReadOnly,
    required this.membersByUid,
    required this.onAssign,
    required this.onStatusChanged,
  });

  final ServiceChecklistTask task;
  final String currentUserId;
  final bool canManage;
  final bool isReadOnly;
  final Map<String, TeamMember> membersByUid;
  final VoidCallback onAssign;
  final ValueChanged<ServiceTaskStatus> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final canChangeStatus =
        !isReadOnly && (canManage || task.assignedUids.contains(currentUserId));
    final assignedNames = task.assignedUids
        .map((uid) => membersByUid[uid]?.qra ?? 'Integrante removido')
        .toList();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE6E5DE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(task.title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
            assignedNames.isEmpty
                ? 'Sem responsável designado'
                : 'Responsável: ${assignedNames.join(', ')}',
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<ServiceTaskStatus>(
                  initialValue: task.status,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    for (final status in ServiceTaskStatus.values)
                      DropdownMenuItem(
                        value: status,
                        child: Text(status.label),
                      ),
                  ],
                  onChanged: canChangeStatus
                      ? (status) {
                          if (status != null) onStatusChanged(status);
                        }
                      : null,
                ),
              ),
              if (canManage) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Designar integrantes',
                  onPressed: onAssign,
                  icon: const Icon(Icons.group_add_outlined),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _NewTaskTemplateDialog extends StatefulWidget {
  const _NewTaskTemplateDialog();

  @override
  State<_NewTaskTemplateDialog> createState() => _NewTaskTemplateDialogState();
}

class _NewTaskTemplateDialogState extends State<_NewTaskTemplateDialog> {
  final _controller = TextEditingController();
  String? _errorMessage;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _controller.text.trim();
    if (title.isEmpty || title.length > 100) {
      setState(
        () => _errorMessage = 'Informe uma tarefa com até 100 caracteres.',
      );
      return;
    }
    Navigator.pop(context, title);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Criar tarefa padrão'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 100,
        decoration: InputDecoration(
          labelText: 'Nome da tarefa',
          errorText: _errorMessage,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Criar')),
      ],
    );
  }
}

class _TaskAssigneesDialog extends StatefulWidget {
  const _TaskAssigneesDialog({
    required this.members,
    required this.selectedUids,
  });

  final List<TeamMember> members;
  final Set<String> selectedUids;

  @override
  State<_TaskAssigneesDialog> createState() => _TaskAssigneesDialogState();
}

class _TaskAssigneesDialogState extends State<_TaskAssigneesDialog> {
  late final Set<String> _selected = widget.selectedUids
      .where((uid) => widget.members.any((member) => member.uid == uid))
      .toSet();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Designar responsáveis'),
      content: SizedBox(
        width: 440,
        child: widget.members.isEmpty
            ? const Text('Não há integrantes cadastrados nesta equipe.')
            : SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final member in widget.members)
                      FilterChip(
                        label: Text(member.qra),
                        selected: _selected.contains(member.uid),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selected.add(member.uid);
                            } else {
                              _selected.remove(member.uid);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selected.toList()),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
