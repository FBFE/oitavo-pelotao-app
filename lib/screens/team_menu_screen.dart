import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models/service_schedule.dart';
import '../models/team_member.dart';
import '../services/service_schedule_repository.dart';
import 'service_checklist_section.dart';
import 'service_schedule_history_screen.dart';
import 'service_schedule_screen.dart';
import 'team_schedule_doubles_screen.dart';

class TeamMenuScreen extends StatefulWidget {
  const TeamMenuScreen({
    required this.teamId,
    required this.currentUserId,
    super.key,
  });

  final String teamId;
  final String currentUserId;

  @override
  State<TeamMenuScreen> createState() => _TeamMenuScreenState();
}

class _TeamMenuScreenState extends State<TeamMenuScreen> {
  final _repository = ServiceScheduleRepository();
  late DateTime _serviceDate;
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _scheduleStream;
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _teamStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _membersStream;

  String get _dateKey => serviceDateKey(_serviceDate);

  @override
  void initState() {
    super.initState();
    _serviceDate = currentServiceDate();
    _scheduleStream = _repository.watchSchedule(widget.teamId, _dateKey);
    _teamStream = _repository.watchTeam(widget.teamId);
    _membersStream = _repository.watchMembers();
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

  void _openSchedule() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => ServiceScheduleScreen(
          teamId: widget.teamId,
          currentUserId: widget.currentUserId,
          initialDate: _serviceDate,
        ),
      ),
    );
  }

  void _openHistory() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => ServiceScheduleHistoryScreen(
          teamId: widget.teamId,
          currentUserId: widget.currentUserId,
        ),
      ),
    );
  }

  void _openScheduleDoubles() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => TeamScheduleDoublesScreen(
          teamId: widget.teamId,
          currentUserId: widget.currentUserId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('Equipe ${widget.teamId}', overflow: TextOverflow.ellipsis),
        actions: [
          if (MediaQuery.sizeOf(context).width > 440)
            TextButton.icon(
              onPressed: _selectDate,
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(_formatDate(_dateKey)),
            )
          else
            IconButton(
              onPressed: _selectDate,
              tooltip: 'Selecionar data do turno',
              icon: const Icon(Icons.calendar_month_outlined),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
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
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Icon(
                          Icons.groups_2_outlined,
                          size: 30,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CENTRAL DA EQUIPE',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: const Color(0xFFE3D1A8),
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.2,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Equipe ${widget.teamId}',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Escala de serviço · Turnos de 24 horas',
                              style: TextStyle(color: Color(0xFFE2E9E4)),
                            ),
                          ],
                        ),
                      ),
                      if (MediaQuery.sizeOf(context).width > 540)
                        Icon(
                          Icons.shield_outlined,
                          color: Colors.white.withValues(alpha: 0.22),
                          size: 60,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Acesso rápido',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cardWidth = constraints.maxWidth >= 740
                        ? (constraints.maxWidth - 16) / 2
                        : constraints.maxWidth;
                    return Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        SizedBox(
                          width: cardWidth,
                          child: _TeamActionCard(
                            icon: Icons.schedule_outlined,
                            title: 'Escala de serviço',
                            description:
                                'Criar ou atualizar a escala deste turno.',
                            actionLabel: 'Abrir escala',
                            onTap: _openSchedule,
                          ),
                        ),
                        SizedBox(
                          width: cardWidth,
                          child: _TeamActionCard(
                            icon: Icons.history_outlined,
                            title: 'Histórico de escalas',
                            description:
                                'Consulte escalas anteriores da equipe.',
                            actionLabel: 'Ver histórico',
                            onTap: _openHistory,
                          ),
                        ),
                        SizedBox(
                          width: cardWidth,
                          child: _TeamActionCard(
                            icon: Icons.groups_2_outlined,
                            title: 'Duplas de horário',
                            description: 'Cadastre pares para designar juntos na escala.',
                            actionLabel: 'Gerenciar duplas',
                            onTap: _openScheduleDoubles,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Checklist do turno',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      'Início às 06:00',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: const Color(0xFF68736B)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Tarefas da escala de ${_formatDate(_dateKey)}',
                  style: const TextStyle(color: Color(0xFF68736B)),
                ),
                const SizedBox(height: 12),
                _buildChecklist(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChecklist() {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _teamStream,
      builder: (context, teamSnapshot) {
        if (teamSnapshot.hasError) {
          return _ChecklistNotice(
            message: 'Não foi possível verificar o P1: ${teamSnapshot.error}',
            isError: true,
          );
        }
        if (teamSnapshot.connectionState == ConnectionState.waiting) {
          return const _ChecklistLoading();
        }

        final isP1 =
            teamSnapshot.data?.data()?['leaderUid'] == widget.currentUserId;
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _membersStream,
          builder: (context, memberSnapshot) {
            if (memberSnapshot.hasError) {
              return _ChecklistNotice(
                message:
                    'Não foi possível carregar os integrantes: '
                    '${memberSnapshot.error}',
                isError: true,
              );
            }
            if (memberSnapshot.connectionState == ConnectionState.waiting) {
              return const _ChecklistLoading();
            }

            final membersByUid = <String, TeamMember>{};
            try {
              for (final document in memberSnapshot.data!.docs) {
                final member = TeamMember.fromDocument(document);
                membersByUid[member.uid] = member;
              }
            } on FormatException catch (error) {
              return _ChecklistNotice(message: error.message, isError: true);
            } on TypeError {
              return const _ChecklistNotice(
                message: 'Os dados públicos de um usuário estão inválidos.',
                isError: true,
              );
            }
            final members =
                membersByUid.values
                    .where((member) => member.teamId == widget.teamId)
                    .toList()
                  ..sort((a, b) => a.fullName.compareTo(b.fullName));

            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _scheduleStream,
              builder: (context, scheduleSnapshot) {
                if (scheduleSnapshot.hasError) {
                  return _ChecklistNotice(
                    message:
                        'Não foi possível carregar a escala: '
                        '${scheduleSnapshot.error}',
                    isError: true,
                  );
                }
                if (scheduleSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const _ChecklistLoading();
                }

                final isScheduleSaved = scheduleSnapshot.data?.exists ?? false;
                final isScheduleExpired = isServiceScheduleExpired(_dateKey);
                if (!isScheduleSaved) {
                  if (isScheduleExpired) {
                    return const _ChecklistNotice(
                      message: 'O turno terminou sem uma escala salva. Não é possível criar ou alterar tarefas.',
                    );
                  }
                  return _ChecklistNotice(
                    message: isP1
                        ? 'Salve a escala deste turno para iniciar e designar as tarefas.'
                        : 'O checklist ficará disponível após o P1 salvar a escala deste turno.',
                    actionLabel: isP1 ? 'Criar escala' : null,
                    onAction: isP1 ? _openSchedule : null,
                  );
                }

                return ServiceChecklistSection(
                  teamId: widget.teamId,
                  dateKey: _dateKey,
                  currentUserId: widget.currentUserId,
                  isP1: isP1,
                  isScheduleSaved: true,
                  members: members,
                  membersByUid: membersByUid,
                  isReadOnly: isScheduleExpired,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _TeamActionCard extends StatelessWidget {
  const _TeamActionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFE7ECE7),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: colorScheme.primary),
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
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: const Color(0xFF68736B)),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      actionLabel,
                      style: TextStyle(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_ios,
                size: 15,
                color: colorScheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChecklistNotice extends StatelessWidget {
  const _ChecklistNotice({
    required this.message,
    this.isError = false,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final bool isError;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isError ? Icons.error_outline : Icons.checklist_outlined,
                  color: isError
                      ? Theme.of(context).colorScheme.error
                      : const Color(0xFF617168),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(message)),
              ],
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.schedule_outlined),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChecklistLoading extends StatelessWidget {
  const _ChecklistLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(28),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

String _formatDate(String dateKey) {
  final parts = dateKey.split('-');
  if (parts.length != 3) return dateKey;
  return '${parts[2]}/${parts[1]}/${parts[0]}';
}
