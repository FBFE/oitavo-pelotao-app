import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models/service_schedule.dart';
import '../services/service_schedule_repository.dart';
import 'service_schedule_screen.dart';

class ServiceScheduleHistoryScreen extends StatelessWidget {
  const ServiceScheduleHistoryScreen({
    required this.teamId,
    required this.currentUserId,
    super.key,
  });

  final String teamId;
  final String currentUserId;

  @override
  Widget build(BuildContext context) {
    final stream = ServiceScheduleRepository().watchSchedules(teamId);
    return Scaffold(
      appBar: AppBar(title: Text('Histórico · Equipe $teamId')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _HistoryMessage(
              icon: Icons.error_outline,
              message:
                  'Não foi possível carregar o histórico: ${snapshot.error}',
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final schedules = <ServiceSchedule>[];
          try {
            schedules.addAll(
              snapshot.data!.docs.map(ServiceSchedule.fromDocument),
            );
          } on FormatException catch (error) {
            return _HistoryMessage(
              icon: Icons.warning_amber_outlined,
              message: 'Uma escala salva está inválida: ${error.message}',
            );
          } on TypeError {
            return const _HistoryMessage(
              icon: Icons.warning_amber_outlined,
              message: 'Os dados de uma escala salva estão inválidos.',
            );
          }

          if (schedules.isEmpty) {
            return const _HistoryMessage(
              icon: Icons.event_note_outlined,
              message: 'Ainda não há escalas salvas para esta equipe.',
            );
          }

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: ListView.separated(
                padding: const EdgeInsets.all(24),
                itemCount: schedules.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final schedule = schedules[index];
                  final initialDate = DateTime.tryParse(schedule.dateKey);
                  final activeSlots = schedule.slots
                      .where((slot) => !slot.isExcluded)
                      .toList();
                  final assignedSlots = activeSlots
                      .where((slot) => slot.memberUids.isNotEmpty)
                      .length;
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFE7ECE7),
                        foregroundColor: const Color(0xFF1F3A32),
                        child: const Icon(Icons.calendar_month_outlined),
                      ),
                      title: Text(
                        _formatDate(schedule.dateKey),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          '${schedule.city} · ${schedule.intervalHours}h por horário · '
                          '$assignedSlots de ${activeSlots.length} horários preenchidos',
                        ),
                      ),
                      trailing: Icon(
                        initialDate == null
                            ? Icons.warning_amber_outlined
                            : Icons.arrow_forward_ios,
                        size: 16,
                      ),
                      onTap: initialDate == null
                          ? null
                          : () {
                              Navigator.of(context).push<void>(
                                MaterialPageRoute(
                                  builder: (context) => ServiceScheduleScreen(
                                    teamId: teamId,
                                    currentUserId: currentUserId,
                                    initialDate: initialDate,
                                  ),
                                ),
                              );
                            },
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: const Color(0xFF617168)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
          ],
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
