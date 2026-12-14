import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models/team_member.dart';
import '../models/team_schedule_double.dart';
import '../services/service_schedule_repository.dart';

class TeamScheduleDoublesScreen extends StatefulWidget {
  const TeamScheduleDoublesScreen({
    required this.teamId,
    required this.currentUserId,
    super.key,
  });

  final String teamId;
  final String currentUserId;

  @override
  State<TeamScheduleDoublesScreen> createState() =>
      _TeamScheduleDoublesScreenState();
}

class _TeamScheduleDoublesScreenState extends State<TeamScheduleDoublesScreen> {
  final _repository = ServiceScheduleRepository();
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _teamStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _membersStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _doublesStream;

  @override
  void initState() {
    super.initState();
    _teamStream = _repository.watchTeam(widget.teamId);
    _membersStream = _repository.watchMembers();
    _doublesStream = _repository.watchTeamScheduleDoubles(widget.teamId);
  }

  Future<void> _addDouble(List<TeamMember> members) async {
    final memberUids = await showDialog<List<String>>(
      context: context,
      builder: (context) => _CreateScheduleDoubleDialog(members: members),
    );
    if (memberUids == null || !mounted) return;

    try {
      await _repository.addTeamScheduleDouble(
        teamId: widget.teamId,
        currentUserId: widget.currentUserId,
        memberUids: memberUids,
      );
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível criar a dupla (${error.code}).',
          isError: true,
        );
      }
    } on ArgumentError catch (error) {
      if (mounted) _showMessage(error.message.toString(), isError: true);
    }
  }

  Future<void> _removeDouble(TeamScheduleDouble scheduleDouble) async {
    try {
      await _repository.removeTeamScheduleDouble(
        teamId: widget.teamId,
        doubleId: scheduleDouble.id,
      );
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível excluir a dupla (${error.code}).',
          isError: true,
        );
      }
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
    return Scaffold(
      appBar: AppBar(title: Text('Duplas de horário · ${widget.teamId}')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _teamStream,
        builder: (context, teamSnapshot) {
          if (teamSnapshot.hasError) {
            return _DoubleScreenMessage(
              message: 'Não foi possível verificar o P1: ${teamSnapshot.error}',
              isError: true,
            );
          }
          if (teamSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final isP1 =
              teamSnapshot.data?.data()?['leaderUid'] == widget.currentUserId;

          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _membersStream,
            builder: (context, memberSnapshot) {
              if (memberSnapshot.hasError) {
                return _DoubleScreenMessage(
                  message:
                      'Não foi possível carregar os integrantes: '
                      '${memberSnapshot.error}',
                  isError: true,
                );
              }
              if (memberSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              late final List<TeamMember> members;
              try {
                members =
                    memberSnapshot.data!.docs
                        .map(TeamMember.fromDocument)
                        .where((member) => member.teamId == widget.teamId)
                        .toList()
                      ..sort((a, b) => a.qra.compareTo(b.qra));
              } on FormatException catch (error) {
                return _DoubleScreenMessage(
                  message: error.message,
                  isError: true,
                );
              } on TypeError {
                return const _DoubleScreenMessage(
                  message: 'Os dados públicos de um usuário estão inválidos.',
                  isError: true,
                );
              }

              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _doublesStream,
                builder: (context, doublesSnapshot) {
                  if (doublesSnapshot.hasError) {
                    return _DoubleScreenMessage(
                      message:
                          'Não foi possível carregar as duplas: '
                          '${doublesSnapshot.error}',
                      isError: true,
                    );
                  }
                  if (doublesSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  late final List<TeamScheduleDouble> doubles;
                  try {
                    doubles = _repository.teamScheduleDoubles(
                      doublesSnapshot.data!,
                    );
                  } on FormatException catch (error) {
                    return _DoubleScreenMessage(
                      message: error.message,
                      isError: true,
                    );
                  } on TypeError {
                    return const _DoubleScreenMessage(
                      message: 'Há dados inválidos em uma dupla cadastrada.',
                      isError: true,
                    );
                  }

                  final membersByUid = {
                    for (final member in members) member.uid: member,
                  };
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const Text(
                        'Cadastre pares fixos para preencher os dois integrantes '
                        'de um horário de uma só vez.',
                      ),
                      if (isP1) ...[
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: members.length < 2
                              ? null
                              : () => _addDouble(members),
                          icon: const Icon(Icons.group_add_outlined),
                          label: const Text('Criar dupla de horário'),
                        ),
                      ] else ...[
                        const SizedBox(height: 16),
                        const _DoubleScreenMessage(
                          message:
                              'Somente o P1 da equipe pode gerenciar duplas.',
                        ),
                      ],
                      const SizedBox(height: 20),
                      if (doubles.isEmpty)
                        const _DoubleScreenMessage(
                          message:
                              'Ainda não há duplas de horário cadastradas.',
                        )
                      else
                        for (final scheduleDouble in doubles)
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.groups_2_outlined),
                              title: Text(
                                scheduleDouble.memberUids
                                    .map(
                                      (uid) =>
                                          membersByUid[uid]?.qra ??
                                          'Integrante fora da equipe',
                                    )
                                    .join(' · '),
                              ),
                              subtitle: const Text('Dupla de horário'),
                              trailing: isP1
                                  ? IconButton(
                                      tooltip: 'Excluir dupla',
                                      onPressed: () =>
                                          _removeDouble(scheduleDouble),
                                      icon: const Icon(Icons.delete_outline),
                                    )
                                  : null,
                            ),
                          ),
                    ],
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

class _CreateScheduleDoubleDialog extends StatefulWidget {
  const _CreateScheduleDoubleDialog({required this.members});

  final List<TeamMember> members;

  @override
  State<_CreateScheduleDoubleDialog> createState() =>
      _CreateScheduleDoubleDialogState();
}

class _CreateScheduleDoubleDialogState
    extends State<_CreateScheduleDoubleDialog> {
  String? _firstUid;
  String? _secondUid;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Criar dupla de horário'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _memberDropdown(
            label: 'Integrante 1',
            value: _firstUid,
            excludedUid: _secondUid,
            onChanged: (uid) => setState(() => _firstUid = uid),
          ),
          const SizedBox(height: 12),
          _memberDropdown(
            label: 'Integrante 2',
            value: _secondUid,
            excludedUid: _firstUid,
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
              : () => Navigator.pop(context, [_firstUid!, _secondUid!]),
          child: const Text('Criar dupla'),
        ),
      ],
    );
  }

  Widget _memberDropdown({
    required String label,
    required String? value,
    required String? excludedUid,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String?>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Selecione o integrante'),
        ),
        for (final member in widget.members)
          if (member.uid != excludedUid)
            DropdownMenuItem<String?>(
              value: member.uid,
              child: Text(member.qra, overflow: TextOverflow.ellipsis),
            ),
      ],
      onChanged: onChanged,
    );
  }
}

class _DoubleScreenMessage extends StatelessWidget {
  const _DoubleScreenMessage({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                isError ? Icons.error_outline : Icons.info_outline,
                color: isError ? Theme.of(context).colorScheme.error : null,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      ),
    );
  }
}
