import 'package:flutter_test/flutter_test.dart';
import 'package:oitavo_pelotao_app/models/service_schedule.dart';
import 'package:oitavo_pelotao_app/models/team_member.dart';
import 'package:oitavo_pelotao_app/models/team_schedule_double.dart';
import 'package:oitavo_pelotao_app/services/service_roster_report.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('builds a 24-hour schedule from 06:00 in one- or two-hour blocks', () {
    final oneHour = ServiceSchedule.empty(
      dateKey: '2026-11-28',
      teamP1Uid: 'p1',
      intervalHours: 1,
    );
    final twoHours = ServiceSchedule.empty(
      dateKey: '2026-11-28',
      teamP1Uid: 'p1',
    );

    expect(oneHour.slots, hasLength(24));
    expect(twoHours.slots, hasLength(12));
    expect(formatServiceRange(0, 120), '06:00 às 08:00');
    expect(formatServiceRange(1080, 1200), '00:00 às 02:00');
    expect(formatServiceRange(1320, 1440), '04:00 às 06:00');
  });

  test('uses the previous service date before 06:00', () {
    expect(
      serviceDateKey(currentServiceDate(DateTime(2026, 12, 14, 5, 59))),
      '2026-12-13',
    );
    expect(
      serviceDateKey(currentServiceDate(DateTime(2026, 12, 14, 6))),
      '2026-12-14',
    );
  });

  test('locks a service schedule at 06:00 after its 24-hour shift', () {
    expect(
      isServiceScheduleExpired('2026-12-13', DateTime(2026, 12, 14, 5, 59)),
      isFalse,
    );
    expect(
      isServiceScheduleExpired('2026-12-13', DateTime(2026, 12, 14, 6)),
      isTrue,
    );
  });

  test('accepts a team schedule double only with two distinct members', () {
    final scheduleDouble = TeamScheduleDouble.fromMap('double-1', {
      'memberUids': ['member-1', 'member-2'],
    });

    expect(scheduleDouble.id, 'double-1');
    expect(scheduleDouble.memberUids, ['member-1', 'member-2']);
    expect(
      () => TeamScheduleDouble.fromMap('invalid', {
        'memberUids': ['member-1', 'member-1'],
      }),
      throwsFormatException,
    );
  });

  test('continues a schedule by rotating ordinary pairs one slot forward', () {
    final previous =
        ServiceSchedule.empty(
          dateKey: '2026-11-28',
          teamP1Uid: 'old-p1',
        ).copyWith(
          slots: [
            for (var index = 0; index < 12; index++)
              ServiceSlot(
                startMinute: index * 120,
                endMinute: (index + 1) * 120,
                memberUids: index == 0
                    ? ['pair-$index', 'temp:old']
                    : ['pair-$index'],
                doubles: const [
                  ServiceDouble(teamId: 'BRAVO', memberUids: ['x']),
                ],
              ),
          ],
          temporaryMembers: const [
            TemporaryScheduleMember(
              id: 'old',
              fullName: 'Temporário',
              qra: 'AL SD PM TEMPORÁRIO',
            ),
          ],
          punishedAssignments: const [
            PunishedAssignment(
              startMinute: 420,
              endMinute: 660,
              memberUids: ['punished'],
            ),
          ],
        );
    final next = ServiceSchedule.empty(
      dateKey: '2026-11-29',
      teamP1Uid: 'new-p1',
    ).rotateFrom(previous, p1Uid: 'new-p1');

    expect(next.slots.first.memberUids, ['pair-11']);
    expect(next.slots[1].memberUids, ['pair-0']);
    expect(next.slots.first.doubles, isEmpty);
    expect(next.punishedAssignments, isEmpty);
    expect(next.temporaryMembers, isEmpty);
  });

  test('omits deleted time slots from the WhatsApp report', () {
    final schedule =
        ServiceSchedule.empty(dateKey: '2026-11-28', teamP1Uid: 'p1').copyWith(
          slots: [
            ServiceSlot(
              startMinute: 0,
              endMinute: 120,
              memberUids: const [],
              isExcluded: true,
            ),
            ServiceSlot(
              startMinute: 120,
              endMinute: 240,
              memberUids: const ['p1'],
            ),
            ...ServiceSchedule.empty(
              dateKey: '2026-11-28',
              teamP1Uid: 'p1',
            ).slots.skip(2),
          ],
        );

    final report = serviceScheduleWhatsAppText(
      teamId: 'ALFA',
      schedule: schedule,
      membersByUid: const {},
    );

    expect(report, isNot(contains('06:00h ÀS 08:00h')));
    expect(report, contains('08:00h ÀS 10:00h'));
    expect(report, isNot(contains('A definir')));
  });

  test('omits unassigned punished periods from reports', () async {
    final schedule =
        ServiceSchedule.empty(dateKey: '2026-11-28', teamP1Uid: 'p1').copyWith(
          punishedAssignments: const [
            PunishedAssignment(
              startMinute: 420,
              endMinute: 660,
              memberUids: [],
            ),
          ],
        );

    final report = serviceScheduleWhatsAppText(
      teamId: 'ALFA',
      schedule: schedule,
      membersByUid: const {},
    );
    final pdf = await buildServiceSchedulePdf(
      teamId: 'ALFA',
      schedule: schedule,
      membersByUid: const {},
    );

    expect(report, isNot(contains('PUNIDOS')));
    expect(report, isNot(contains('13:00h ÀS 17:00h')));
    expect(report, isNot(contains('0 Sem punidos')));
    expect(report, isNot(contains('A definir')));
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
  });

  test('produces the WhatsApp report and a valid PDF document', () async {
    const p1 = TeamMember(
      uid: 'p1',
      fullName: 'Ana Silva',
      qra: 'AL SD PM ANA',
      teamId: 'ALFA',
    );
    const member = TeamMember(
      uid: 'member',
      fullName: 'João Prado',
      qra: 'AL SD PM PRADO',
      teamId: 'ALFA',
    );
    const extra = TeamMember(
      uid: 'extra',
      fullName: 'Maria Fontes',
      qra: 'AL SD PM FONTES',
      teamId: 'BRAVO',
    );
    const punished = TeamMember(
      uid: 'punished',
      fullName: 'João Bianca',
      qra: 'AL SD PM BIANCA',
      teamId: 'ALFA',
    );
    final schedule =
        ServiceSchedule.empty(dateKey: '2026-11-28', teamP1Uid: 'p1').copyWith(
          slots: [
            ServiceSlot(
              startMinute: 0,
              endMinute: 120,
              memberUids: const ['member'],
              doubles: const [
                ServiceDouble(teamId: 'BRAVO', memberUids: ['member', 'extra']),
              ],
            ),
            ...ServiceSchedule.empty(
              dateKey: '2026-11-28',
              teamP1Uid: 'p1',
            ).slots.skip(1),
          ],
          punishedAssignments: const [
            PunishedAssignment(
              startMinute: 420,
              endMinute: 660,
              memberUids: ['punished'],
            ),
          ],
        );
    final membersByUid = {
      'p1': p1,
      'member': member,
      'extra': extra,
      'punished': punished,
    };

    final report = serviceScheduleWhatsAppText(
      teamId: 'ALFA',
      schedule: schedule,
      membersByUid: membersByUid,
    );
    final pdf = await buildServiceSchedulePdf(
      teamId: 'ALFA',
      schedule: schedule,
      membersByUid: membersByUid,
    );

    expect(report, contains('TURNO: 06:00h ÀS 06:00h'));
    expect(report, contains('06:00h ÀS 08:00h'));
    expect(report, contains('AL SD PM PRADO'));
    expect(report, contains('PUNIDOS'));
    expect(report, contains('13:00h ÀS 17:00h'));
    expect(report, contains('DOBRA DE SERVIÇO'));
    expect(report, contains('EQUIPE BRAVO'));
    expect(report, contains('Total efetivo: 4'));
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
  });

  test('does not label temporary members in schedule reports', () async {
    const temporary = TeamMember(
      uid: 'temp:member-1',
      fullName: 'João Prado',
      qra: 'AL SD PM PRADO',
      teamId: 'ALFA',
    );
    final schedule =
        ServiceSchedule.empty(dateKey: '2026-11-28', teamP1Uid: 'p1').copyWith(
          slots: [
            ServiceSlot(
              startMinute: 0,
              endMinute: 120,
              memberUids: const ['temp:member-1'],
            ),
            ...ServiceSchedule.empty(
              dateKey: '2026-11-28',
              teamP1Uid: 'p1',
            ).slots.skip(1),
          ],
          temporaryMembers: const [
            TemporaryScheduleMember(
              id: 'member-1',
              fullName: 'João Prado',
              qra: 'AL SD PM PRADO',
            ),
          ],
        );
    final report = serviceScheduleWhatsAppText(
      teamId: 'ALFA',
      schedule: schedule,
      membersByUid: {'temp:member-1': temporary},
    );
    final pdf = await buildServiceSchedulePdf(
      teamId: 'ALFA',
      schedule: schedule,
      membersByUid: {'temp:member-1': temporary},
    );

    expect(report, contains('AL SD PM PRADO'));
    expect(report, isNot(contains('TEMPORÁRIO')));
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
  });
}
