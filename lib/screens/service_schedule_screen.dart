import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../models/service_schedule.dart';
import '../models/team_member.dart';
import '../models/team_schedule_double.dart';
import '../services/service_roster_report.dart';
import '../services/service_schedule_repository.dart';
import 'service_checklist_section.dart';

class ServiceScheduleScreen extends StatefulWidget {
  const ServiceScheduleScreen({
    required this.teamId,
    required this.currentUserId,
    this.initialDate,
    super.key,
  });

  final String teamId;
  final String currentUserId;
  final DateTime? initialDate;

  @override
  State<ServiceScheduleScreen> createState() => _ServiceScheduleScreenState();
}

class _ServiceScheduleScreenState extends State<ServiceScheduleScreen> {
  final _repository = ServiceScheduleRepository();
  late DateTime _serviceDate;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _membersStream;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _teamScheduleDoublesStream;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _teamTemporaryMembersStream;
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _teamStream;
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _scheduleStream;

  String get _dateKey => serviceDateKey(_serviceDate);

  @override
  void initState() {
    super.initState();
    final initialDate = widget.initialDate;
    _serviceDate = initialDate == null
        ? currentServiceDate()
        : DateTime(initialDate.year, initialDate.month, initialDate.day);
    _membersStream = _repository.watchMembers();
    _teamScheduleDoublesStream = _repository.watchTeamScheduleDoubles(
      widget.teamId,
    );
    _teamTemporaryMembersStream = _repository.watchTeamTemporaryMembers(
      widget.teamId,
    );
    _teamStream = _repository.watchTeam(widget.teamId);
    _scheduleStream = _repository.watchSchedule(widget.teamId, _dateKey);
  }

  Future<void> _selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _serviceDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    setState(() {
      _serviceDate = DateTime(date.year, date.month, date.day);
      _scheduleStream = _repository.watchSchedule(widget.teamId, _dateKey);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Escala ${widget.teamId}'),
        actions: [
          TextButton.icon(
            onPressed: _selectDate,
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(_formatDate(_dateKey)),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _membersStream,
        builder: (context, memberSnapshot) {
          if (memberSnapshot.hasError) {
            return _ScheduleError(
              message:
                  'Não foi possível carregar os usuários: '
                  '${memberSnapshot.error}',
            );
          }
          if (memberSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          late final Map<String, TeamMember> membersByUid;
          try {
            membersByUid = _repository.membersByUid(memberSnapshot.data!);
          } on FormatException catch (error) {
            return _ScheduleError(message: error.message.toString());
          } on TypeError {
            return const _ScheduleError(
              message: 'Os dados públicos de um usuário estão inválidos.',
            );
          }

          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: _teamStream,
            builder: (context, teamSnapshot) {
              if (teamSnapshot.hasError) {
                return _ScheduleError(
                  message:
                      'Não foi possível verificar o P1: '
                      '${teamSnapshot.error}',
                );
              }
              if (teamSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final leaderUid = teamSnapshot.data?.data()?['leaderUid'];
              final isP1 = leaderUid == widget.currentUserId;

              return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: _scheduleStream,
                builder: (context, scheduleSnapshot) {
                  if (scheduleSnapshot.hasError) {
                    return _ScheduleError(
                      message:
                          'Não foi possível carregar a escala: '
                          '${scheduleSnapshot.error}',
                    );
                  }
                  if (scheduleSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  ServiceSchedule? schedule;
                  try {
                    if (scheduleSnapshot.data?.exists ?? false) {
                      schedule = ServiceSchedule.fromDocument(
                        scheduleSnapshot.data!,
                      );
                    }
                  } on FormatException catch (error) {
                    return _ScheduleError(message: error.message.toString());
                  } on TypeError {
                    return const _ScheduleError(
                      message: 'Os dados salvos da escala estão inválidos.',
                    );
                  }

                  final isScheduleExpired = isServiceScheduleExpired(_dateKey);
                  if (schedule == null && (!isP1 || isScheduleExpired)) {
                    return _ScheduleEmpty(isExpired: isScheduleExpired);
                  }

                  final resolvedSchedule =
                      schedule ??
                      ServiceSchedule.empty(
                        dateKey: _dateKey,
                        teamP1Uid: widget.currentUserId,
                      );
                  return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _teamTemporaryMembersStream,
                    builder: (context, temporaryMembersSnapshot) {
                      if (temporaryMembersSnapshot.hasError) {
                        return _ScheduleError(
                          message:
                              'Não foi possível carregar os usuários '
                              'temporários da equipe: '
                              '${temporaryMembersSnapshot.error}',
                        );
                      }
                      if (temporaryMembersSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      late final List<TemporaryScheduleMember>
                      teamTemporaryMembers;
                      try {
                        teamTemporaryMembers = _repository.teamTemporaryMembers(
                          temporaryMembersSnapshot.data!,
                        );
                      } on FormatException catch (error) {
                        return _ScheduleError(message: error.message);
                      } on TypeError {
                        return const _ScheduleError(
                          message:
                              'Há dados inválidos em um usuário temporário '
                              'da equipe.',
                        );
                      }

                      return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: _teamScheduleDoublesStream,
                        builder: (context, doublesSnapshot) {
                          if (doublesSnapshot.hasError) {
                            return _ScheduleError(
                              message:
                                  'Não foi possível carregar as duplas do grupo: '
                                  '${doublesSnapshot.error}',
                            );
                          }
                          if (doublesSnapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          late final List<TeamScheduleDouble>
                          teamScheduleDoubles;
                          try {
                            teamScheduleDoubles = _repository
                                .teamScheduleDoubles(doublesSnapshot.data!);
                          } on FormatException catch (error) {
                            return _ScheduleError(message: error.message);
                          } on TypeError {
                            return const _ScheduleError(
                              message:
                                  'Há dados inválidos em uma dupla cadastrada.',
                            );
                          }
                          return _ScheduleEditor(
                            key: ValueKey(_dateKey),
                            teamId: widget.teamId,
                            currentUserId: widget.currentUserId,
                            isP1: isP1,
                            canEdit: isP1 && !isScheduleExpired,
                            canDelete: schedule?.p1Uid == widget.currentUserId,
                            isScheduleExpired: isScheduleExpired,
                            isSaved: scheduleSnapshot.data?.exists ?? false,
                            schedule: resolvedSchedule,
                            membersByUid: membersByUid,
                            teamTemporaryMembers: teamTemporaryMembers,
                            teamScheduleDoubles: teamScheduleDoubles,
                            repository: _repository,
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _ScheduleEditor extends StatefulWidget {
  const _ScheduleEditor({
    required this.teamId,
    required this.currentUserId,
    required this.isP1,
    required this.canEdit,
    required this.canDelete,
    required this.isScheduleExpired,
    required this.isSaved,
    required this.schedule,
    required this.membersByUid,
    required this.teamTemporaryMembers,
    required this.teamScheduleDoubles,
    required this.repository,
    super.key,
  });

  final String teamId;
  final String currentUserId;
  final bool isP1;
  final bool canEdit;
  final bool canDelete;
  final bool isScheduleExpired;
  final bool isSaved;
  final ServiceSchedule schedule;
  final Map<String, TeamMember> membersByUid;
  final List<TemporaryScheduleMember> teamTemporaryMembers;
  final List<TeamScheduleDouble> teamScheduleDoubles;
  final ServiceScheduleRepository repository;

  @override
  State<_ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<_ScheduleEditor> {
  late ServiceSchedule _schedule;
  late TextEditingController _cityController;
  bool _isSaved = false;
  bool _isSaving = false;
  bool _isDeleting = false;

  bool get _canEdit => widget.canEdit && !_isDeleting;

  @override
  void initState() {
    super.initState();
    _schedule = widget.schedule;
    _isSaved = widget.isSaved;
    _cityController = TextEditingController(text: _schedule.city);
  }

  @override
  void didUpdateWidget(covariant _ScheduleEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSaved != oldWidget.isSaved) {
      _schedule = widget.schedule;
      _isSaved = widget.isSaved;
      _cityController.text = _schedule.city;
    }
  }

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  Map<String, TeamMember> get _scheduleMembersByUid {
    final members = {...widget.membersByUid};
    for (final temporary in _schedule.temporaryMembers) {
      members[temporary.uid] = TeamMember(
        uid: temporary.uid,
        fullName: temporary.fullName,
        qra: temporary.qra,
        teamId: widget.teamId,
      );
    }
    return members;
  }

  List<TeamMember> get _teamMembers =>
      _scheduleMembersByUid.values
          .where((member) => member.teamId == widget.teamId)
          .toList()
        ..sort((a, b) => a.qra.compareTo(b.qra));

  List<TeamMember> get _registeredTeamMembers =>
      widget.membersByUid.values
          .where((member) => member.teamId == widget.teamId)
          .toList()
        ..sort((a, b) => a.qra.compareTo(b.qra));

  List<TeamMember> _membersForTeam(String teamId) =>
      _scheduleMembersByUid.values
          .where((member) => member.teamId == teamId)
          .toList()
        ..sort((a, b) => a.qra.compareTo(b.qra));

  void _updateSlot(int index, ServiceSlot slot) {
    final slots = [..._schedule.slots];
    slots[index] = slot;
    setState(() => _schedule = _schedule.copyWith(slots: slots));
  }

  Future<void> _changeInterval(int? intervalHours) async {
    if (intervalHours == null || intervalHours == _schedule.intervalHours) {
      return;
    }
    final hasAssignments =
        _schedule.slots.any(
          (slot) =>
              slot.isExcluded ||
              slot.memberUids.isNotEmpty ||
              slot.doubles.isNotEmpty,
        ) ||
        _schedule.punishedAssignments.isNotEmpty;
    if (hasAssignments) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Alterar duração dos horários?'),
          content: const Text(
            'Os horários e as designações ordinárias e de dobra serão '
            'reiniciados e os horários excluídos serão restaurados. '
            'Punidos e usuários temporários serão mantidos.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Alterar'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      _schedule =
          ServiceSchedule.empty(
            dateKey: _schedule.dateKey,
            teamP1Uid: widget.currentUserId,
            city: _schedule.city,
            intervalHours: intervalHours,
          ).copyWith(
            punishedAssignments: _schedule.punishedAssignments,
            temporaryMembers: _schedule.temporaryMembers,
          );
    });
  }

  Future<void> _continuePrevious() async {
    try {
      final previous = await widget.repository.findPreviousSchedule(
        widget.teamId,
        _schedule.dateKey,
      );
      if (!mounted) return;
      if (previous == null) {
        _showMessage('Não há uma escala anterior para continuar.');
        return;
      }
      final rotated = _schedule.rotateFrom(
        previous,
        p1Uid: widget.currentUserId,
      );
      setState(() {
        _schedule = rotated.copyWith(city: previous.city);
        _cityController.text = previous.city;
      });
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível carregar a escala anterior (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    } on FormatException catch (error) {
      if (mounted) _showMessage(error.message.toString(), isError: true);
    }
  }

  Future<void> _save() async {
    if (!_canEdit || _isSaving) return;
    final city = _cityController.text.trim();
    if (city.isEmpty) {
      _showMessage('Informe a cidade do serviço.', isError: true);
      return;
    }
    setState(() => _isSaving = true);
    try {
      await widget.repository.saveSchedule(
        teamId: widget.teamId,
        currentUserId: widget.currentUserId,
        schedule: _schedule.copyWith(city: city, p1Uid: widget.currentUserId),
      );
      if (mounted) {
        setState(() {
          _schedule = _schedule.copyWith(
            city: city,
            p1Uid: widget.currentUserId,
          );
          _isSaved = true;
        });
        _showMessage('Escala salva. O próximo P1 poderá dar continuidade.');
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível salvar a escala (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteSchedule() async {
    if (!widget.canDelete || !_isSaved || _isDeleting || _isSaving) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir escala?'),
        content: const Text(
          'A escala e o checklist deste turno serão excluídos. '
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir escala'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await widget.repository.deleteSchedule(
        teamId: widget.teamId,
        currentUserId: widget.currentUserId,
        dateKey: _schedule.dateKey,
      );
      if (mounted) _showMessage('Escala excluída.');
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível excluir a escala (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  Future<void> _copyWhatsApp() async {
    final text = serviceScheduleWhatsAppText(
      teamId: widget.teamId,
      schedule: _schedule.copyWith(city: _cityController.text.trim()),
      membersByUid: _scheduleMembersByUid,
    );
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        _showMessage('Texto da escala copiado para colar no WhatsApp.');
      }
    } on PlatformException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível copiar o texto (${error.code}).',
          isError: true,
        );
      }
    }
  }

  void _previewPdf() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => _SchedulePdfPreview(
          teamId: widget.teamId,
          schedule: _schedule.copyWith(city: _cityController.text.trim()),
          membersByUid: _scheduleMembersByUid,
        ),
      ),
    );
  }

  Future<void> _addDouble(int slotIndex) async {
    final teamOptions = serviceTeamNames
        .where((team) => team != widget.teamId)
        .toList();
    if (teamOptions.isEmpty) return;
    final assignment = await showDialog<ServiceDouble>(
      context: context,
      builder: (context) => _DoubleAssignmentDialog(
        availableTeams: teamOptions,
        membersForTeam: _membersForTeam,
      ),
    );
    if (assignment == null || !mounted) return;
    final slot = _schedule.slots[slotIndex];
    _updateSlot(
      slotIndex,
      slot.copyWith(doubles: [...slot.doubles, assignment]),
    );
  }

  Future<void> _assignTeamScheduleDouble(int slotIndex) async {
    final registeredUids = _registeredTeamMembers
        .map((member) => member.uid)
        .toSet();
    final availableDoubles = widget.teamScheduleDoubles
        .where(
          (scheduleDouble) =>
              scheduleDouble.memberUids.every(registeredUids.contains),
        )
        .toList();
    if (availableDoubles.isEmpty) {
      _showMessage(
        'Cadastre uma dupla de horário no grupo antes de usar esta opção.',
      );
      return;
    }

    final useTeamDouble = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Designar por equipe?'),
        content: const Text(
          'Deseja preencher este horário com uma dupla cadastrada do grupo?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Escolher dupla'),
          ),
        ],
      ),
    );
    if (useTeamDouble != true || !mounted) return;

    final slot = _schedule.slots[slotIndex];
    if (slot.memberUids.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Substituir integrantes deste horário?'),
          content: const Text(
            'A dupla escolhida substituirá os integrantes já designados.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Continuar'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    final selectedDouble = await showDialog<TeamScheduleDouble>(
      context: context,
      builder: (context) => _TeamScheduleDoubleSelectionDialog(
        doubles: availableDoubles,
        membersByUid: _scheduleMembersByUid,
      ),
    );
    if (selectedDouble == null || !mounted) return;
    _updateSlot(
      slotIndex,
      _schedule.slots[slotIndex].copyWith(
        memberUids: selectedDouble.memberUids,
      ),
    );
  }

  Future<void> _addPunished() async {
    final assignment = await showDialog<PunishedAssignment>(
      context: context,
      builder: (context) => _PunishedAssignmentDialog(members: _teamMembers),
    );
    if (assignment == null || !mounted) return;
    setState(() {
      _schedule = _schedule.copyWith(
        punishedAssignments: [..._schedule.punishedAssignments, assignment]
          ..sort((a, b) => a.startMinute.compareTo(b.startMinute)),
      );
    });
  }

  Future<void> _editPunished(int index) async {
    final assignment = await showDialog<PunishedAssignment>(
      context: context,
      builder: (context) => _PunishedAssignmentDialog(
        members: _teamMembers,
        assignment: _schedule.punishedAssignments[index],
      ),
    );
    if (assignment == null || !mounted) return;
    final assignments = [..._schedule.punishedAssignments]
      ..[index] = assignment
      ..sort((a, b) => a.startMinute.compareTo(b.startMinute));
    setState(() {
      _schedule = _schedule.copyWith(punishedAssignments: assignments);
    });
  }

  Future<void> _addTemporaryMember() async {
    final temporary = await showDialog<TemporaryScheduleMember>(
      context: context,
      builder: (context) =>
          _TemporaryMemberDialog(existingMembers: widget.teamTemporaryMembers),
    );
    if (temporary == null || !mounted) return;
    final existingMember = widget.teamTemporaryMembers
        .where((member) => member.id == temporary.id)
        .firstOrNull;
    late final TemporaryScheduleMember selectedMember;
    try {
      selectedMember =
          existingMember ??
          await widget.repository.addTeamTemporaryMember(
            teamId: widget.teamId,
            member: temporary,
          );
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível salvar o usuário temporário (${error.code}).',
          isError: true,
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _schedule = _schedule.copyWith(
        temporaryMembers: [
          ..._schedule.temporaryMembers,
          if (!_schedule.temporaryMembers.any(
            (member) => member.id == selectedMember.id,
          ))
            selectedMember,
        ],
      );
    });
  }

  Future<void> _deleteTeamTemporaryMember(
    TemporaryScheduleMember temporary,
  ) async {
    try {
      await widget.repository.removeTeamTemporaryMember(
        teamId: widget.teamId,
        memberId: temporary.id,
      );
      if (mounted) _showMessage('Usuário temporário excluído da equipe.');
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível excluir o usuário temporário (${error.code}).',
          isError: true,
        );
      }
    }
  }

  Future<void> _toggleSlotExcluded(int index) async {
    final slot = _schedule.slots[index];
    if (!slot.isExcluded) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Excluir horário?'),
          content: Text(
            '${formatServiceRange(slot.startMinute, slot.endMinute)} será '
            'omitido do PDF e do texto do WhatsApp. Você poderá restaurá-lo '
            'depois.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Excluir horário'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }
    _updateSlot(index, slot.copyWith(isExcluded: !slot.isExcluded));
  }

  void _removeTemporaryMember(TemporaryScheduleMember temporary) {
    final uid = temporary.uid;
    final isAssigned =
        _schedule.slots.any(
          (slot) =>
              slot.memberUids.contains(uid) ||
              slot.doubles.any(
                (assignment) => assignment.memberUids.contains(uid),
              ),
        ) ||
        _schedule.punishedAssignments.any(
          (assignment) => assignment.memberUids.contains(uid),
        );
    if (isAssigned) {
      _showMessage(
        'Remova primeiro o integrante dos horários para excluí-lo.',
        isError: true,
      );
      return;
    }
    setState(() {
      _schedule = _schedule.copyWith(
        temporaryMembers: _schedule.temporaryMembers
            .where((member) => member.id != temporary.id)
            .toList(),
      );
    });
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Map<String, int> _hoursPerMember() {
    final hours = <String, int>{};
    for (final slot in _schedule.slots) {
      if (slot.isExcluded) continue;
      final assignedUids = <String>{
        ...slot.memberUids.where((uid) => uid.isNotEmpty),
        for (final assignment in slot.doubles)
          ...assignment.memberUids.where((uid) => uid.isNotEmpty),
        for (final assignment in _schedule.punishedAssignments)
          if (assignment.startMinute < slot.endMinute &&
              assignment.endMinute > slot.startMinute)
            ...assignment.memberUids.where((uid) => uid.isNotEmpty),
      };
      for (final uid in assignedUids) {
        hours.update(uid, (hoursWorked) => hoursWorked + 1, ifAbsent: () => 1);
      }
    }
    return hours;
  }

  @override
  Widget build(BuildContext context) {
    final members = _teamMembers;
    final repeated =
        _hoursPerMember().entries.where((entry) => entry.value > 1).toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = constraints.maxWidth < 850
            ? constraints.maxWidth
            : 850.0;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_canEdit)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          widget.isScheduleExpired
                              ? 'Este turno já terminou. A escala está somente para consulta.'
                              : 'Modo de visualização. Somente o P1 atual pode alterar a escala.',
                        ),
                      ),
                    ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Serviço de 24 horas',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '06:00h às 06:00h do dia seguinte · '
                            '${widget.isScheduleExpired
                                ? 'Turno encerrado'
                                : _canEdit
                                ? (_isSaved ? 'Escala salva' : 'Rascunho')
                                : 'Somente leitura'}',
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _cityController,
                            enabled: _canEdit,
                            decoration: const InputDecoration(
                              labelText: 'Cidade',
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (value) {
                              setState(
                                () =>
                                    _schedule = _schedule.copyWith(city: value),
                              );
                            },
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<int>(
                            initialValue: _schedule.intervalHours,
                            decoration: const InputDecoration(
                              labelText: 'Duração dos horários',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(value: 1, child: Text('1 hora')),
                              DropdownMenuItem(
                                value: 2,
                                child: Text('2 horas'),
                              ),
                            ],
                            onChanged: _canEdit ? _changeInterval : null,
                          ),
                          const SizedBox(height: 14),
                          if (_canEdit && !_isSaved)
                            OutlinedButton.icon(
                              onPressed: _continuePrevious,
                              icon: const Icon(Icons.skip_next),
                              label: const Text('Continuar escala anterior'),
                            ),
                          if (repeated.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3D6),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Atenção: integrante em mais de um horário',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  for (final entry in repeated)
                                    Text(
                                      '${_scheduleMembersByUid[entry.key]?.qra ?? 'Integrante'}'
                                      ' — ${entry.value} horários',
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (widget.teamTemporaryMembers.isNotEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Usuários temporários cadastrados na equipe',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            for (final temporary in widget.teamTemporaryMembers)
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.person_outline),
                                title: Text(temporary.fullName),
                                subtitle: Text(temporary.qra),
                                trailing: _canEdit
                                    ? IconButton(
                                        tooltip: 'Excluir da equipe',
                                        onPressed: () =>
                                            _deleteTeamTemporaryMember(
                                              temporary,
                                            ),
                                        icon: const Icon(Icons.delete_outline),
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (_schedule.temporaryMembers.isNotEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Usuários temporários desta escala',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            for (final temporary in _schedule.temporaryMembers)
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.person_add_alt_1),
                                title: Text(temporary.fullName),
                                subtitle: Text('${temporary.qra} · TEMPORÁRIO'),
                                trailing: _canEdit
                                    ? IconButton(
                                        tooltip: 'Excluir temporário',
                                        onPressed: () =>
                                            _removeTemporaryMember(temporary),
                                        icon: const Icon(Icons.delete_outline),
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      const Expanded(
                        child: _SectionTitle(
                          title: 'Serviço ordinário',
                          subtitle: 'Selecione a dupla de cada horário.',
                        ),
                      ),
                      if (_canEdit)
                        TextButton.icon(
                          onPressed: _addTemporaryMember,
                          icon: const Icon(Icons.person_add_alt_1),
                          label: const Text('Usuário temporário'),
                        ),
                    ],
                  ),
                  for (var index = 0; index < _schedule.slots.length; index++)
                    _SlotCard(
                      slot: _schedule.slots[index],
                      members: members,
                      membersByUid: _scheduleMembersByUid,
                      canEdit: _canEdit,
                      onToggleExcluded: () => _toggleSlotExcluded(index),
                      onMemberChanged: (pairIndex, uid) {
                        final slot = _schedule.slots[index];
                        final pair = [...slot.memberUids];
                        while (pair.length <= pairIndex) {
                          pair.add('');
                        }
                        pair[pairIndex] = uid ?? '';
                        _updateSlot(
                          index,
                          slot.copyWith(
                            memberUids: pair
                                .where((item) => item.isNotEmpty)
                                .toList(),
                          ),
                        );
                      },
                      onAddDouble: () => _addDouble(index),
                      onAssignTeamScheduleDouble: () =>
                          _assignTeamScheduleDouble(index),
                      onRemoveDouble: (doubleIndex) {
                        final slot = _schedule.slots[index];
                        final doubles = [...slot.doubles]
                          ..removeAt(doubleIndex);
                        _updateSlot(index, slot.copyWith(doubles: doubles));
                      },
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _SectionTitle(
                          title: 'Punidos',
                          subtitle:
                              'Horários próprios, inclusive períodos maiores.',
                        ),
                      ),
                      if (_canEdit)
                        IconButton.filledTonal(
                          tooltip: 'Adicionar punido',
                          onPressed: _addPunished,
                          icon: const Icon(Icons.add),
                        ),
                    ],
                  ),
                  if (_schedule.punishedAssignments.isEmpty)
                    const Card(
                      child: ListTile(
                        leading: Icon(Icons.check_circle_outline),
                        title: Text('0 sem punidos'),
                      ),
                    )
                  else
                    for (
                      var index = 0;
                      index < _schedule.punishedAssignments.length;
                      index++
                    )
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.schedule),
                          onTap: _canEdit ? () => _editPunished(index) : null,
                          title: Text(
                            formatServiceRange(
                              _schedule.punishedAssignments[index].startMinute,
                              _schedule.punishedAssignments[index].endMinute,
                            ),
                          ),
                          subtitle: Text(
                            _schedule.punishedAssignments[index].memberUids
                                .map(
                                  (uid) =>
                                      _scheduleMembersByUid[uid]?.qra ??
                                      'Integrante removido',
                                )
                                .join(', '),
                          ),
                          trailing: _canEdit
                              ? Wrap(
                                  spacing: 4,
                                  children: [
                                    IconButton(
                                      tooltip: 'Editar horário e integrantes',
                                      onPressed: () => _editPunished(index),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                    IconButton(
                                      tooltip: 'Remover',
                                      onPressed: () {
                                        final assignments = [
                                          ..._schedule.punishedAssignments,
                                        ]..removeAt(index);
                                        setState(
                                          () => _schedule = _schedule.copyWith(
                                            punishedAssignments: assignments,
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                )
                              : null,
                        ),
                      ),
                  ServiceChecklistSection(
                    teamId: widget.teamId,
                    dateKey: _schedule.dateKey,
                    currentUserId: widget.currentUserId,
                    isP1: widget.isP1,
                    isReadOnly: widget.isScheduleExpired || _isDeleting,
                    isScheduleSaved: _isSaved && !_isDeleting,
                    members: _registeredTeamMembers,
                    membersByUid: _scheduleMembersByUid,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _copyWhatsApp,
                        icon: const Icon(Icons.copy),
                        label: const Text('Copiar texto WhatsApp'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _previewPdf,
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: const Text('Pré-visualizar PDF'),
                      ),
                      if (widget.canDelete)
                        OutlinedButton.icon(
                          onPressed: _isDeleting || _isSaving
                              ? null
                              : _deleteSchedule,
                          icon: _isDeleting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.delete_outline),
                          label: Text(
                            _isDeleting ? 'Excluindo...' : 'Excluir escala',
                          ),
                        ),
                      if (_canEdit)
                        FilledButton.icon(
                          onPressed: _isSaving ? null : _save,
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(
                            _isSaving ? 'Salvando...' : 'Salvar escala',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SlotCard extends StatelessWidget {
  const _SlotCard({
    required this.slot,
    required this.members,
    required this.membersByUid,
    required this.canEdit,
    required this.onToggleExcluded,
    required this.onMemberChanged,
    required this.onAddDouble,
    required this.onAssignTeamScheduleDouble,
    required this.onRemoveDouble,
  });

  final ServiceSlot slot;
  final List<TeamMember> members;
  final Map<String, TeamMember> membersByUid;
  final bool canEdit;
  final VoidCallback onToggleExcluded;
  final void Function(int pairIndex, String? uid) onMemberChanged;
  final VoidCallback onAddDouble;
  final VoidCallback onAssignTeamScheduleDouble;
  final ValueChanged<int> onRemoveDouble;

  String _qra(String uid) {
    final qra = membersByUid[uid]?.qra ?? 'Integrante removido';
    return uid.startsWith('temp:') ? '$qra · TEMPORÁRIO' : qra;
  }

  @override
  Widget build(BuildContext context) {
    final pair = [...slot.memberUids];
    while (pair.length < 2) {
      pair.add('');
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    formatServiceRange(slot.startMinute, slot.endMinute),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                if (canEdit)
                  IconButton(
                    tooltip: slot.isExcluded
                        ? 'Restaurar horário'
                        : 'Excluir horário',
                    onPressed: onToggleExcluded,
                    icon: Icon(
                      slot.isExcluded
                          ? Icons.restore_from_trash_outlined
                          : Icons.delete_outline,
                    ),
                  ),
              ],
            ),
            if (slot.isExcluded)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F0EC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  canEdit
                      ? 'HORÁRIO EXCLUÍDO · Não aparecerá no PDF nem no texto '
                            'do WhatsApp. Use restaurar para incluí-lo novamente.'
                      : 'HORÁRIO EXCLUÍDO DA ESCALA',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              )
            else ...[
              const SizedBox(height: 8),
              if (slot.memberUids.length < 2)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3D6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    slot.memberUids.isEmpty
                        ? 'A DEFINIR · Ninguém designado para este horário.'
                        : 'A DEFINIR · Falta designar mais um integrante.',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              for (var index = 0; index < 2; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _MemberDropdown(
                    label: 'Integrante ${index + 1}',
                    members: members,
                    value: pair[index].isEmpty ? null : pair[index],
                    currentValueLabel: membersByUid[pair[index]]?.qra,
                    excludedUid: pair[1 - index].isEmpty
                        ? null
                        : pair[1 - index],
                    enabled: canEdit,
                    onChanged: (uid) => onMemberChanged(index, uid),
                  ),
                ),
              if (canEdit)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: onAssignTeamScheduleDouble,
                    icon: const Icon(Icons.groups_2_outlined),
                    label: const Text('Designar por dupla do grupo'),
                  ),
                ),
              for (var index = 0; index < slot.doubles.length; index++)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF1EB),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.swap_horiz, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'DOBRA · EQUIPE ${slot.doubles[index].teamId}\n'
                          '${slot.doubles[index].memberUids.map(_qra).join(' · ')}',
                        ),
                      ),
                      if (canEdit)
                        IconButton(
                          constraints: const BoxConstraints(),
                          padding: EdgeInsets.zero,
                          tooltip: 'Remover dobra',
                          onPressed: () => onRemoveDouble(index),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                    ],
                  ),
                ),
              if (canEdit) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: onAddDouble,
                    icon: const Icon(Icons.add),
                    label: const Text('Adicionar dupla de dobra'),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _MemberDropdown extends StatelessWidget {
  const _MemberDropdown({
    required this.label,
    required this.members,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.excludedUid,
    this.currentValueLabel,
  });

  final String label;
  final List<TeamMember> members;
  final String? value;
  final String? excludedUid;
  final String? currentValueLabel;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = members.where((member) => member.uid != excludedUid);
    final selectedMemberIsUnavailable =
        value != null && !members.any((member) => member.uid == value);
    return DropdownButtonFormField<String?>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Selecione o integrante'),
        ),
        if (selectedMemberIsUnavailable)
          DropdownMenuItem<String?>(
            value: value,
            child: Text(
              '${currentValueLabel ?? 'Integrante fora da equipe'} '
              '(fora da equipe)',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        for (final member in options)
          DropdownMenuItem<String?>(
            value: member.uid,
            child: Text(
              member.uid.startsWith('temp:')
                  ? '${member.qra} (TEMP.)'
                  : member.qra,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: enabled ? onChanged : null,
    );
  }
}

class _DoubleAssignmentDialog extends StatefulWidget {
  const _DoubleAssignmentDialog({
    required this.availableTeams,
    required this.membersForTeam,
  });

  final List<String> availableTeams;
  final List<TeamMember> Function(String) membersForTeam;

  @override
  State<_DoubleAssignmentDialog> createState() =>
      _DoubleAssignmentDialogState();
}

class _DoubleAssignmentDialogState extends State<_DoubleAssignmentDialog> {
  late String _teamId = widget.availableTeams.first;
  String? _firstUid;
  String? _secondUid;

  @override
  Widget build(BuildContext context) {
    final members = widget.membersForTeam(_teamId);
    return AlertDialog(
      title: const Text('Adicionar dupla de dobra'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _teamId,
            decoration: const InputDecoration(labelText: 'Equipe'),
            items: [
              for (final team in widget.availableTeams)
                DropdownMenuItem(value: team, child: Text('EQUIPE $team')),
            ],
            onChanged: (teamId) {
              if (teamId == null) return;
              setState(() {
                _teamId = teamId;
                _firstUid = null;
                _secondUid = null;
              });
            },
          ),
          const SizedBox(height: 12),
          _MemberDropdown(
            label: 'Integrante 1',
            members: members,
            value: _firstUid,
            enabled: true,
            onChanged: (uid) => setState(() => _firstUid = uid),
          ),
          const SizedBox(height: 10),
          _MemberDropdown(
            label: 'Integrante 2',
            members: members,
            value: _secondUid,
            excludedUid: _firstUid,
            enabled: true,
            onChanged: (uid) => setState(() => _secondUid = uid),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _firstUid == null || _secondUid == null
              ? null
              : () => Navigator.pop(
                  context,
                  ServiceDouble(
                    teamId: _teamId,
                    memberUids: [_firstUid!, _secondUid!],
                  ),
                ),
          child: const Text('Adicionar'),
        ),
      ],
    );
  }
}

class _TeamScheduleDoubleSelectionDialog extends StatefulWidget {
  const _TeamScheduleDoubleSelectionDialog({
    required this.doubles,
    required this.membersByUid,
  });

  final List<TeamScheduleDouble> doubles;
  final Map<String, TeamMember> membersByUid;

  @override
  State<_TeamScheduleDoubleSelectionDialog> createState() =>
      _TeamScheduleDoubleSelectionDialogState();
}

class _TeamScheduleDoubleSelectionDialogState
    extends State<_TeamScheduleDoubleSelectionDialog> {
  String? _selectedDoubleId;

  @override
  Widget build(BuildContext context) {
    final selectedDouble = widget.doubles
        .where((scheduleDouble) => scheduleDouble.id == _selectedDoubleId)
        .firstOrNull;
    return AlertDialog(
      title: const Text('Escolher dupla do grupo'),
      content: DropdownButtonFormField<String?>(
        initialValue: _selectedDoubleId,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Dupla de horário',
          border: OutlineInputBorder(),
        ),
        items: [
          const DropdownMenuItem<String?>(
            value: null,
            child: Text('Selecione a dupla'),
          ),
          for (final scheduleDouble in widget.doubles)
            DropdownMenuItem<String?>(
              value: scheduleDouble.id,
              child: Text(
                scheduleDouble.memberUids
                    .map(
                      (uid) =>
                          widget.membersByUid[uid]?.qra ??
                          'Integrante fora da equipe',
                    )
                    .join(' · '),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (id) => setState(() => _selectedDoubleId = id),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: selectedDouble == null
              ? null
              : () => Navigator.pop(context, selectedDouble),
          child: const Text('Designar dupla'),
        ),
      ],
    );
  }
}

class _TemporaryMemberDialog extends StatefulWidget {
  const _TemporaryMemberDialog({required this.existingMembers});

  final List<TemporaryScheduleMember> existingMembers;

  @override
  State<_TemporaryMemberDialog> createState() => _TemporaryMemberDialogState();
}

class _TemporaryMemberDialogState extends State<_TemporaryMemberDialog> {
  final _nameController = TextEditingController();
  final _qraController = TextEditingController();
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _qraController.dispose();
    super.dispose();
  }

  void _submit() {
    final fullName = _nameController.text.trim();
    final qraRemainder = _qraController.text.trim();
    if (fullName.length < 3 || qraRemainder.isEmpty) {
      setState(() => _errorMessage = 'Informe o nome completo e o QRA.');
      return;
    }
    Navigator.pop(
      context,
      TemporaryScheduleMember(
        id: DateTime.now().microsecondsSinceEpoch.toRadixString(36),
        fullName: fullName,
        qra: 'AL SD PM $qraRemainder'.toUpperCase(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adicionar usuário temporário'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.existingMembers.isNotEmpty) ...[
              const Text('Reutilizar usuário temporário da equipe:'),
              const SizedBox(height: 4),
              for (final member in widget.existingMembers)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(member.fullName),
                  subtitle: Text(member.qra),
                  trailing: const Icon(Icons.add_circle_outline),
                  onTap: () => Navigator.pop(context, member),
                ),
              const Divider(),
              const Text('Ou cadastre um novo:'),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nome completo'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _qraController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'QRA',
                prefixText: 'AL SD PM ',
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              'Será salvo nesta equipe para reutilização em outras escalas. '
              'Não cria conta nem aparece no diretório.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Adicionar')),
      ],
    );
  }
}

class _PunishedAssignmentDialog extends StatefulWidget {
  const _PunishedAssignmentDialog({required this.members, this.assignment});

  final List<TeamMember> members;
  final PunishedAssignment? assignment;

  @override
  State<_PunishedAssignmentDialog> createState() =>
      _PunishedAssignmentDialogState();
}

class _PunishedAssignmentDialogState extends State<_PunishedAssignmentDialog> {
  late TimeOfDay _start;
  late TimeOfDay _end;
  late final Set<String> _selected;
  String? _validationMessage;

  @override
  void initState() {
    super.initState();
    final assignment = widget.assignment;
    _start = assignment == null
        ? const TimeOfDay(hour: 13, minute: 0)
        : _fromOffset(assignment.startMinute);
    _end = assignment == null
        ? const TimeOfDay(hour: 17, minute: 0)
        : _fromOffset(assignment.endMinute);
    _selected = assignment?.memberUids.toSet() ?? {};
  }

  int _toOffset(TimeOfDay time) =>
      (time.hour * 60 + time.minute - 360 + 1440) % 1440;

  TimeOfDay _fromOffset(int minuteOffset) {
    final minutes = (minuteOffset + 360) % 1440;
    return TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
  }

  Future<void> _selectTime({required bool start}) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
      helpText: start ? 'Início do serviço' : 'Fim do serviço',
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (start) {
        _start = selected;
      } else {
        _end = selected;
      }
      _validationMessage = null;
    });
  }

  void _submit() {
    if (_selected.isEmpty) {
      setState(
        () => _validationMessage = 'Selecione pelo menos um integrante.',
      );
      return;
    }
    final start = _toOffset(_start);
    var end = _toOffset(_end);
    if (end <= start) end += 1440;
    if (end > 1440) {
      setState(
        () => _validationMessage =
            'O horário deve terminar até 06:00, fim do turno de 24 horas.',
      );
      return;
    }
    Navigator.pop(
      context,
      PunishedAssignment(
        startMinute: start,
        endMinute: end,
        memberUids: _selected.toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.assignment == null ? 'Designar punidos' : 'Editar punidos',
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _selectTime(start: true),
                      child: Text('Início ${_start.format(context)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _selectTime(start: false),
                      child: Text('Fim ${_end.format(context)}'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Integrantes',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              if (widget.members.isEmpty)
                const Text('Não há integrantes cadastrados nesta equipe.')
              else
                Wrap(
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
              if (_validationMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _validationMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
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
          onPressed: _submit,
          child: Text(
            widget.assignment == null ? 'Adicionar' : 'Salvar alterações',
          ),
        ),
      ],
    );
  }
}

class _SchedulePdfPreview extends StatelessWidget {
  const _SchedulePdfPreview({
    required this.teamId,
    required this.schedule,
    required this.membersByUid,
  });

  final String teamId;
  final ServiceSchedule schedule;
  final Map<String, TeamMember> membersByUid;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pré-visualização do PDF')),
      body: PdfPreview(
        build: (format) => buildServiceSchedulePdf(
          teamId: teamId,
          schedule: schedule,
          membersByUid: membersByUid,
          pageFormat: format,
        ),
        canChangeOrientation: false,
        canChangePageFormat: false,
        initialPageFormat: PdfPageFormat.a4,
        pdfFileName: 'escala_${teamId.toLowerCase()}_${schedule.dateKey}.pdf',
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 8, 2, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ScheduleError extends StatelessWidget {
  const _ScheduleError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}

class _ScheduleEmpty extends StatelessWidget {
  const _ScheduleEmpty({this.isExpired = false});

  final bool isExpired;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          isExpired
              ? 'O turno já terminou e não existe uma escala salva para esta data.'
              : 'Ainda não existe uma escala para esta data. '
                    'O P1 da equipe poderá criá-la.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

String _formatDate(String dateKey) {
  final parts = dateKey.split('-');
  if (parts.length != 3) return dateKey;
  return '${parts[2]}/${parts[1]}/${parts[0]}';
}
