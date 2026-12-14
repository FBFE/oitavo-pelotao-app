import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models/leadership.dart';
import '../models/team_member.dart';
import '../services/leadership_repository.dart';

class LeadershipScreen extends StatefulWidget {
  const LeadershipScreen({
    required this.currentUserId,
    required this.members,
    super.key,
  });

  final String currentUserId;
  final List<TeamMember> members;

  @override
  State<LeadershipScreen> createState() => _LeadershipScreenState();
}

class _LeadershipScreenState extends State<LeadershipScreen> {
  final _repository = LeadershipRepository();
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _positionsStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _dutiesStream;

  @override
  void initState() {
    super.initState();
    _positionsStream = _repository.watchPositions();
    _dutiesStream = _repository.watchDuties();
  }

  Map<String, TeamMember> get _membersByUid => {
    for (final member in widget.members) member.uid: member,
  };

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<String?> _chooseMember({
    required String title,
    required String? excludeUid,
  }) {
    final candidates =
        widget.members.where((member) => member.uid != excludeUid).toList()
          ..sort((a, b) => a.fullName.compareTo(b.fullName));
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 440,
          height: 420,
          child: candidates.isEmpty
              ? const Center(child: Text('Não há outro integrante cadastrado.'))
              : ListView.separated(
                  itemCount: candidates.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final member = candidates[index];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFE7ECE7),
                        foregroundColor: const Color(0xFF1F3A32),
                        child: Text(
                          String.fromCharCode(member.fullName.runes.first)
                              .toUpperCase(),
                        ),
                      ),
                      title: Text(member.qra),
                      subtitle: Text('${member.fullName} · ${member.teamId}'),
                      onTap: () => Navigator.pop(context, member.uid),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }

  Future<void> _claimSheriff() async {
    try {
      await _repository.claimSheriff(widget.currentUserId);
      if (mounted) _showMessage('Você assumiu o cargo de Xerife.');
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível assumir o Xerifado (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    }
  }

  Future<void> _transferSheriff(String? currentSheriffUid) async {
    final newUid = await _chooseMember(
      title: 'Transferir Xerifado',
      excludeUid: currentSheriffUid,
    );
    if (newUid == null || !mounted) return;
    try {
      await _repository.transferSheriff(
        currentUserId: widget.currentUserId,
        newUserId: newUid,
      );
      if (mounted) _showMessage('O Xerifado foi transferido.');
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível transferir o Xerifado (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    }
  }

  Future<void> _transferDeputy({required LeadershipPositions positions}) async {
    final newUid = await _chooseMember(
      title: 'Transferir Subxerifado',
      excludeUid: positions.deputyUid,
    );
    if (newUid == null || !mounted) return;
    try {
      await _repository.transferDeputy(
        currentUserId: widget.currentUserId,
        newUserId: newUid,
      );
      if (mounted) _showMessage('O Subxerifado foi transferido.');
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível transferir o Subxerifado (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    }
  }

  Future<_LeadershipDutyInput?> _showDutyDialog({
    required LeadershipSection section,
    LeadershipDuty? duty,
    String initialTitle = '',
  }) {
    return showDialog<_LeadershipDutyInput>(
      context: context,
      builder: (context) => _LeadershipDutyDialog(
        members: widget.members,
        section: section,
        duty: duty,
        initialTitle: initialTitle,
      ),
    );
  }

  Future<void> _addDuty(
    LeadershipSection section, {
    String initialTitle = '',
  }) async {
    final input = await _showDutyDialog(
      section: section,
      initialTitle: initialTitle,
    );
    if (input == null || !mounted) return;
    try {
      await _repository.createDuty(
        createdByUid: widget.currentUserId,
        section: section,
        title: input.title,
        description: input.description,
        assignedUid: input.assignedUid,
        isStandard: input.isStandard,
      );
      if (mounted) _showMessage('Atribuição adicionada.');
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível adicionar a atribuição (${error.code}).',
          isError: true,
        );
      }
    }
  }

  Future<void> _editDuty(LeadershipDuty duty) async {
    final input = await _showDutyDialog(section: duty.section, duty: duty);
    if (input == null || !mounted) return;
    try {
      await _repository.updateDuty(
        dutyId: duty.id,
        title: input.title,
        description: input.description,
        assignedUid: input.assignedUid,
        isStandard: input.isStandard,
      );
      if (mounted) _showMessage('Atribuição atualizada.');
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível atualizar a atribuição (${error.code}).',
          isError: true,
        );
      }
    }
  }

  Future<void> _deleteDuty(LeadershipDuty duty) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remover atribuição?'),
        content: Text('A atribuição “${duty.title}” será removida.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deleteDuty(duty.id);
      if (mounted) _showMessage('Atribuição removida.');
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível remover a atribuição (${error.code}).',
          isError: true,
        );
      }
    }
  }

  Future<void> _changeDutyStatus(
    LeadershipDuty duty,
    LeadershipDutyStatus status,
  ) async {
    try {
      await _repository.updateDutyStatus(dutyId: duty.id, status: status);
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível atualizar o status (${error.code}).',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _positionsStream,
      builder: (context, positionSnapshot) {
        if (positionSnapshot.hasError) {
          return _LeadershipError(
            message:
                'Não foi possível carregar os cargos: '
                '${positionSnapshot.error}',
          );
        }
        if (positionSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        late final LeadershipPositions positions;
        try {
          positions = LeadershipPositions.fromDocument(positionSnapshot.data!);
        } on FormatException catch (error) {
          return _LeadershipError(message: error.message);
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _dutiesStream,
          builder: (context, dutySnapshot) {
            if (dutySnapshot.hasError) {
              return _LeadershipError(
                message:
                    'Não foi possível carregar as atribuições: '
                    '${dutySnapshot.error}',
              );
            }
            if (dutySnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            late final List<LeadershipDuty> duties;
            try {
              duties = dutySnapshot.data!.docs
                  .map(LeadershipDuty.fromDocument)
                  .toList();
            } on FormatException catch (error) {
              return _LeadershipError(message: error.message);
            }

            return _buildDashboard(positions: positions, duties: duties);
          },
        );
      },
    );
  }

  Widget _buildDashboard({
    required LeadershipPositions positions,
    required List<LeadershipDuty> duties,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSheriff = positions.sheriffUid == widget.currentUserId;
    final isDeputy = positions.deputyUid == widget.currentUserId;
    final canManageSpecific = isSheriff || isDeputy;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = constraints.maxWidth < 1000
            ? constraints.maxWidth
            : 1000.0;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1F3A32), Color(0xFF315649)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ORGANIZAÇÃO DO PELOTÃO',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: const Color(0xFFE3D1A8),
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Atribuições do Xerife',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Cargos, tarefas e responsabilidades específicas de todo o 8º Pelotão.',
                          style: TextStyle(color: Color(0xFFE2E9E4)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (positions.sheriffUid == null) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: Text(
                                'O Xerifado ainda não foi assumido. O primeiro integrante que assumir ficará como Xerife do pelotão.',
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: _claimSheriff,
                              icon: const Icon(Icons.military_tech_outlined),
                              label: const Text('Assumir Xerifado'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  LayoutBuilder(
                    builder: (context, seatConstraints) {
                      final width = seatConstraints.maxWidth >= 700
                          ? (seatConstraints.maxWidth - 14) / 2
                          : seatConstraints.maxWidth;
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          SizedBox(
                            width: width,
                            child: _LeadershipSeatCard(
                              title: 'Xerife',
                              icon: Icons.military_tech_outlined,
                              member: _membersByUid[positions.sheriffUid],
                              vacant: positions.sheriffUid == null,
                              actionLabel: isSheriff
                                  ? 'Transferir Xerifado'
                                  : null,
                              onAction: isSheriff
                                  ? () => _transferSheriff(positions.sheriffUid)
                                  : null,
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: _LeadershipSeatCard(
                              title: 'Subxerife',
                              icon: Icons.supervisor_account_outlined,
                              member: _membersByUid[positions.deputyUid],
                              vacant: positions.deputyUid == null,
                              actionLabel: isSheriff || isDeputy
                                  ? positions.deputyUid == null
                                        ? 'Designar Subxerife'
                                        : 'Transferir Subxerifado'
                                  : null,
                              onAction: isSheriff || isDeputy
                                  ? () => _transferDeputy(positions: positions)
                                  : null,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  _buildDutySection(
                    section: LeadershipSection.sheriff,
                    duties: duties,
                    membersByUid: _membersByUid,
                    canManage: isSheriff,
                  ),
                  const SizedBox(height: 16),
                  _buildDutySection(
                    section: LeadershipSection.deputy,
                    duties: duties,
                    membersByUid: _membersByUid,
                    canManage: isSheriff || isDeputy,
                  ),
                  const SizedBox(height: 16),
                  _buildDutySection(
                    section: LeadershipSection.specific,
                    duties: duties,
                    membersByUid: _membersByUid,
                    canManage: canManageSpecific,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Os ocupantes e as atribuições ficam visíveis aos integrantes. Tarefas atribuídas podem ter o status atualizado pelo responsável.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colorScheme.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDutySection({
    required LeadershipSection section,
    required List<LeadershipDuty> duties,
    required Map<String, TeamMember> membersByUid,
    required bool canManage,
  }) {
    final sectionDuties = duties
        .where((duty) => duty.section == section)
        .toList();
    final title = switch (section) {
      LeadershipSection.sheriff => 'Atribuições do Xerife',
      LeadershipSection.deputy => 'Atribuições do Subxerife',
      LeadershipSection.specific => 'Atribuições específicas',
    };
    final description = switch (section) {
      LeadershipSection.sheriff =>
        'Tarefas do Xerifado, com responsáveis e tarefas padrão.',
      LeadershipSection.deputy =>
        'Tarefas do Subxerifado, com responsáveis e tarefas padrão.',
      LeadershipSection.specific =>
        'Funções como Aluno P5, Aluno Hora e Aluno Mídia.',
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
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
                        title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: const Color(0xFF1F3A32),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: const Color(0xFF68736B)),
                      ),
                    ],
                  ),
                ),
                if (canManage && section != LeadershipSection.specific)
                  IconButton.filledTonal(
                    tooltip: 'Adicionar tarefa',
                    onPressed: () => _addDuty(section),
                    icon: const Icon(Icons.add),
                  ),
              ],
            ),
            if (section == LeadershipSection.specific && canManage) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final title in const [
                    'Aluno P5',
                    'Aluno Hora',
                    'Aluno Mídia',
                  ])
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 17),
                      label: Text(title),
                      onPressed: () => _addDuty(
                        LeadershipSection.specific,
                        initialTitle: title,
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => _addDuty(LeadershipSection.specific),
                    icon: const Icon(Icons.add),
                    label: const Text('Outra atribuição'),
                  ),
                ],
              ),
            ],
            if (sectionDuties.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(
                  canManage
                      ? 'Nenhuma atribuição cadastrada. Use + para adicionar.'
                      : 'Nenhuma atribuição cadastrada.',
                  style: const TextStyle(color: Color(0xFF68736B)),
                ),
              )
            else ...[
              const SizedBox(height: 12),
              for (final duty in sectionDuties)
                _LeadershipDutyCard(
                  duty: duty,
                  assignedMember: duty.assignedUid == null
                      ? null
                      : membersByUid[duty.assignedUid],
                  currentUserId: widget.currentUserId,
                  canManage: canManage,
                  onEdit: () => _editDuty(duty),
                  onDelete: () => _deleteDuty(duty),
                  onStatusChanged: (status) => _changeDutyStatus(duty, status),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LeadershipSeatCard extends StatelessWidget {
  const _LeadershipSeatCard({
    required this.title,
    required this.icon,
    required this.member,
    required this.vacant,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final IconData icon;
  final TeamMember? member;
  final bool vacant;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: const Color(0xFFE7ECE7),
              foregroundColor: const Color(0xFF1F3A32),
              child: Icon(icon),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    vacant
                        ? 'Cargo não designado'
                        : member?.qra ?? 'Integrante removido',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF68736B)),
                  ),
                ],
              ),
            ),
            if (actionLabel != null && onAction != null)
              IconButton(
                tooltip: actionLabel,
                onPressed: onAction,
                icon: const Icon(Icons.swap_horiz),
              ),
          ],
        ),
      ),
    );
  }
}

class _LeadershipDutyCard extends StatelessWidget {
  const _LeadershipDutyCard({
    required this.duty,
    required this.assignedMember,
    required this.currentUserId,
    required this.canManage,
    required this.onEdit,
    required this.onDelete,
    required this.onStatusChanged,
  });

  final LeadershipDuty duty;
  final TeamMember? assignedMember;
  final String currentUserId;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<LeadershipDutyStatus> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final canChangeStatus = canManage || duty.assignedUid == currentUserId;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6E5DE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  duty.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (duty.isStandard)
                const Chip(
                  label: Text('Padrão'),
                  visualDensity: VisualDensity.compact,
                ),
              if (canManage)
                PopupMenuButton<String>(
                  tooltip: 'Opções da atribuição',
                  onSelected: (value) {
                    if (value == 'edit') onEdit();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Editar')),
                    PopupMenuItem(value: 'delete', child: Text('Remover')),
                  ],
                ),
            ],
          ),
          if (duty.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(duty.description),
          ],
          const SizedBox(height: 8),
          Text(
            assignedMember == null
                ? 'Responsável: não designado'
                : 'Responsável: ${assignedMember!.qra}',
            style: const TextStyle(color: Color(0xFF68736B)),
          ),
          if (duty.section != LeadershipSection.specific) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: canChangeStatus
                  ? PopupMenuButton<LeadershipDutyStatus>(
                      tooltip: 'Alterar status',
                      initialValue: duty.status,
                      onSelected: onStatusChanged,
                      itemBuilder: (context) => [
                        for (final status in LeadershipDutyStatus.values)
                          PopupMenuItem(
                            value: status,
                            child: Text(status.label),
                          ),
                      ],
                      child: Chip(
                        avatar: const Icon(Icons.task_alt_outlined, size: 17),
                        label: Text(duty.status.label),
                      ),
                    )
                  : Chip(label: Text(duty.status.label)),
            ),
          ],
        ],
      ),
    );
  }
}

class _LeadershipDutyDialog extends StatefulWidget {
  const _LeadershipDutyDialog({
    required this.members,
    required this.section,
    this.duty,
    this.initialTitle = '',
  });

  final List<TeamMember> members;
  final LeadershipSection section;
  final LeadershipDuty? duty;
  final String initialTitle;

  @override
  State<_LeadershipDutyDialog> createState() => _LeadershipDutyDialogState();
}

class _LeadershipDutyDialogState extends State<_LeadershipDutyDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  String? _assignedUid;
  late bool _isStandard;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.duty?.title ?? widget.initialTitle,
    );
    _descriptionController = TextEditingController(
      text: widget.duty?.description ?? '',
    );
    _assignedUid = widget.duty?.assignedUid;
    _isStandard = widget.duty?.isStandard ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    if (title.isEmpty || description.isEmpty) {
      setState(() => _errorMessage = 'Informe o nome e a descrição.');
      return;
    }
    if (widget.section == LeadershipSection.specific &&
        (_assignedUid == null || _assignedUid!.isEmpty)) {
      setState(() => _errorMessage = 'Selecione a pessoa responsável.');
      return;
    }
    Navigator.pop(
      context,
      _LeadershipDutyInput(
        title: title,
        description: description,
        assignedUid: _assignedUid?.isEmpty == true ? null : _assignedUid,
        isStandard: _isStandard,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final memberUids = widget.members.map((member) => member.uid).toSet();
    final missingAssignee =
        _assignedUid != null && !memberUids.contains(_assignedUid);
    final items = <DropdownMenuItem<String>>[
      if (widget.section == LeadershipSection.specific)
        const DropdownMenuItem(
          value: '',
          enabled: false,
          child: Text('Selecione um integrante'),
        )
      else
        const DropdownMenuItem(value: '', child: Text('Sem responsável')),
      if (missingAssignee)
        DropdownMenuItem(
          value: _assignedUid,
          child: const Text('Integrante removido'),
        ),
      for (final member in widget.members)
        DropdownMenuItem(value: member.uid, child: Text(member.qra)),
    ];

    return AlertDialog(
      title: Text(
        widget.duty == null ? 'Nova atribuição' : 'Editar atribuição',
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nome da tarefa/função',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descriptionController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Descrição'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _assignedUid ?? '',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Responsável'),
                items: items,
                onChanged: (value) => setState(() => _assignedUid = value),
              ),
              if (widget.section != LeadershipSection.specific) ...[
                const SizedBox(height: 4),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isStandard,
                  title: const Text('Tarefa padrão do cargo'),
                  subtitle: const Text(
                    'Permanece na lista quando o titular é transferido.',
                  ),
                  onChanged: (value) =>
                      setState(() => _isStandard = value ?? false),
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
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
          child: Text(widget.duty == null ? 'Adicionar' : 'Salvar'),
        ),
      ],
    );
  }
}

class _LeadershipDutyInput {
  const _LeadershipDutyInput({
    required this.title,
    required this.description,
    required this.assignedUid,
    required this.isStandard,
  });

  final String title;
  final String description;
  final String? assignedUid;
  final bool isStandard;
}

class _LeadershipError extends StatelessWidget {
  const _LeadershipError({required this.message});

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
