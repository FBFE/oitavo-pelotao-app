import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/service_schedule.dart';
import '../models/team_member.dart';

String serviceScheduleWhatsAppText({
  required String teamId,
  required ServiceSchedule schedule,
  required Map<String, TeamMember> membersByUid,
}) {
  String qra(String uid) {
    final value = membersByUid[uid]?.qra.toUpperCase() ?? 'Integrante removido';
    return uid.startsWith('temp:') ? '$value (TEMPORÁRIO)' : value;
  }

  final p1 = qra(schedule.p1Uid);
  final text = StringBuffer()
    ..writeln('ESTADO DE MATO GROSSO')
    ..writeln('SECRETARIA DE SEGURANÇA PÚBLICA')
    ..writeln('POLÍCIA MILITAR')
    ..writeln('9º COMANDO REGIONAL')
    ..writeln('8º PELOTÃO, 35° CFSD')
    ..writeln('🚔👮👮🏿‍♂️🚔')
    ..writeln()
    ..writeln('CIDADE: ${schedule.city.toUpperCase()}')
    ..writeln('DATA: ${_formatDate(schedule.dateKey)}')
    ..writeln('TURNO: 06:00h ÀS 06:00h')
    ..writeln()
    ..writeln('Serviço Ordinário Equipe: EQUIPE $teamId')
    ..writeln()
    ..writeln('ALUNO P1')
    ..writeln(p1)
    ..writeln();

  for (final slot in schedule.slots.where(
    (slot) => !slot.isExcluded && _hasAssignedUids(slot.memberUids),
  )) {
    text
      ..writeln(
        '${formatServiceTime(slot.startMinute)}h ÀS '
        '${formatServiceTime(slot.endMinute)}h',
      )
      ..writeln(slot.memberUids.map(qra).join('\n'))
      ..writeln();
  }

  final punished = schedule.punishedAssignments
      .where((assignment) => _hasAssignedUids(assignment.memberUids))
      .toList();
  if (punished.isNotEmpty) {
    text
      ..writeln('PUNIDOS')
      ..writeln();
    for (final assignment in punished) {
      text
        ..writeln(
          '${formatServiceTime(assignment.startMinute)}h ÀS '
          '${formatServiceTime(assignment.endMinute)}h',
        )
        ..writeln(assignment.memberUids.map(qra).join('\n'));
    }
  }

  final doubles = <({int start, int end, String teamId, List<String> uids})>[];
  for (final slot in schedule.slots.where((slot) => !slot.isExcluded)) {
    for (final assignment in slot.doubles.where(
      (assignment) => _hasAssignedUids(assignment.memberUids),
    )) {
      doubles.add((
        start: slot.startMinute,
        end: slot.endMinute,
        teamId: assignment.teamId,
        uids: assignment.memberUids,
      ));
    }
  }
  text
    ..writeln()
    ..writeln('DOBRA DE SERVIÇO');
  if (doubles.isEmpty) {
    text.writeln('0 Sem dobra');
  } else {
    for (final assignment in doubles) {
      text
        ..writeln(
          'EQUIPE ${assignment.teamId} - '
          '${formatServiceTime(assignment.start)}h ÀS '
          '${formatServiceTime(assignment.end)}h',
        )
        ..writeln(assignment.uids.map(qra).join('\n'));
    }
  }

  text
    ..writeln()
    ..writeln('Total efetivo: ${_effectiveCount(schedule)}');
  return text.toString().trimRight();
}

Future<Uint8List> buildServiceSchedulePdf({
  required String teamId,
  required ServiceSchedule schedule,
  required Map<String, TeamMember> membersByUid,
  PdfPageFormat pageFormat = PdfPageFormat.a4,
}) async {
  final regularFont = pw.Font.ttf(
    await rootBundle.load('assets/fonts/DejaVuSans.ttf'),
  );
  final boldFont = pw.Font.ttf(
    await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'),
  );
  final crestData = await rootBundle.load('assets/images/brasao_pmmt.png');
  final crest = pw.MemoryImage(
    crestData.buffer.asUint8List(
      crestData.offsetInBytes,
      crestData.lengthInBytes,
    ),
  );
  final document = pw.Document(
    theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
  );
  final activeSlots = schedule.slots
      .where(
        (slot) =>
            !slot.isExcluded &&
            (_hasAssignedUids(slot.memberUids) ||
                slot.doubles.any(
                  (assignment) => _hasAssignedUids(assignment.memberUids),
                )),
      )
      .toList();
  final punished = schedule.punishedAssignments
      .where((assignment) => _hasAssignedUids(assignment.memberUids))
      .toList();
  final hasPunished = punished.isNotEmpty;
  final effectiveCount = _effectiveCount(schedule);
  final doubleCount = activeSlots.fold<int>(
    0,
    (total, slot) =>
        total +
        slot.doubles
            .where((assignment) => _hasAssignedUids(assignment.memberUids))
            .length,
  );
  final punishedCount = punished.fold<int>(
    0,
    (total, assignment) => total + assignment.memberUids.length,
  );
  final rowCount = activeSlots.length > punished.length
      ? activeSlots.length
      : punished.length;
  final doubleColumnIndex = hasPunished ? 2 : 1;
  final columnWidths = <int, pw.TableColumnWidth>{
    0: const pw.FlexColumnWidth(1.35),
    if (hasPunished) 1: const pw.FlexColumnWidth(1),
    doubleColumnIndex: const pw.FlexColumnWidth(1.2),
  };

  document.addPage(
    pw.MultiPage(
      pageFormat: pageFormat,
      margin: const pw.EdgeInsets.all(24),
      header: (context) => pw.Column(
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.SizedBox(
                width: 52,
                height: 58,
                child: pw.Image(crest, fit: pw.BoxFit.contain),
              ),
              pw.SizedBox(width: 8),
              pw.Expanded(
                child: pw.Text(
                  'Estado de Mato Grosso\n'
                  'Secretaria de Segurança Pública\n'
                  'Polícia Militar\n'
                  '9º Comando Regional\n'
                  '8º Pelotão, 35° CFSD',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    lineSpacing: 3,
                  ),
                ),
              ),
              pw.SizedBox(width: 60),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text('CIDADE: ${schedule.city.toUpperCase()}'),
              ),
              pw.Text('EQUIPE: EQUIPE $teamId'),
            ],
          ),
          pw.SizedBox(height: 5),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('DATA: ${_formatDate(schedule.dateKey)}'),
              pw.Text('TURNO: 06:00H ÀS 06:00H'),
            ],
          ),
          pw.SizedBox(height: 14),
        ],
      ),
      build: (context) => [
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.6),
          columnWidths: columnWidths,
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey300),
              children: [
                _pdfCell('SERVIÇO ORDINÁRIO', bold: true, centered: true),
                if (hasPunished)
                  _pdfCell(
                    'PUNIDOS ($punishedCount)',
                    bold: true,
                    centered: true,
                  ),
                _pdfCell(
                  'DOBRA DE SERVIÇO ($doubleCount)',
                  bold: true,
                  centered: true,
                ),
              ],
            ),
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey100),
              children: [
                _pdfCell(
                  'P1  ${_qra(membersByUid, schedule.p1Uid)}',
                  bold: true,
                ),
                if (hasPunished) _pdfCell('Punidos'),
                _pdfCell(doubleCount == 0 ? '0 Sem dobra' : 'Dobras'),
              ],
            ),
            for (var index = 0; index < rowCount; index++)
              pw.TableRow(
                decoration: index.isEven
                    ? const pw.BoxDecoration(color: PdfColors.grey100)
                    : null,
                children: [
                  _pdfCell(
                    index < activeSlots.length &&
                            _hasAssignedUids(activeSlots[index].memberUids)
                        ? '${formatServiceRange(activeSlots[index].startMinute, activeSlots[index].endMinute)}\n'
                              '${_memberQras(membersByUid, activeSlots[index].memberUids)}'
                        : '',
                  ),
                  if (hasPunished)
                    _pdfCell(
                      index < punished.length
                          ? '${formatServiceRange(punished[index].startMinute, punished[index].endMinute)}\n'
                                '${_memberQras(membersByUid, punished[index].memberUids)}'
                          : '',
                    ),
                  _pdfCell(
                    index >= activeSlots.length ||
                            !activeSlots[index].doubles.any(
                              (assignment) =>
                                  _hasAssignedUids(assignment.memberUids),
                            )
                        ? ''
                        : activeSlots[index].doubles
                              .where(
                                (assignment) =>
                                    _hasAssignedUids(assignment.memberUids),
                              )
                              .map(
                                (assignment) =>
                                    'EQUIPE ${assignment.teamId} - '
                                    '${formatServiceRange(activeSlots[index].startMinute, activeSlots[index].endMinute)}\n'
                                    '${_memberQras(membersByUid, assignment.memberUids)}',
                              )
                              .join('\n\n'),
                  ),
                ],
              ),
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                _pdfCell('$effectiveCount  Efetivo de serviço', bold: true),
                if (hasPunished)
                  _pdfCell('$punishedCount  Efetivo punido', bold: true),
                _pdfCell('$doubleCount  Duplas de dobra', bold: true),
              ],
            ),
          ],
        ),
      ],
    ),
  );
  return document.save();
}

pw.Widget _pdfCell(String value, {bool bold = false, bool centered = false}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.all(5),
    child: pw.Text(
      value,
      textAlign: centered ? pw.TextAlign.center : pw.TextAlign.left,
      style: pw.TextStyle(
        fontSize: 8,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        lineSpacing: 2,
      ),
    ),
  );
}

String _memberQras(Map<String, TeamMember> membersByUid, List<String> uids) {
  if (uids.isEmpty) return 'A definir';
  return uids.map((uid) => _qra(membersByUid, uid)).join('\n');
}

bool _hasAssignedUids(List<String> uids) => uids.any((uid) => uid.isNotEmpty);

String _qra(Map<String, TeamMember> membersByUid, String uid) {
  final value = membersByUid[uid]?.qra.toUpperCase() ?? 'Integrante removido';
  return uid.startsWith('temp:') ? '$value (TEMPORÁRIO)' : value;
}

int _effectiveCount(ServiceSchedule schedule) {
  return {
    schedule.p1Uid,
    for (final slot in schedule.slots.where((slot) => !slot.isExcluded))
      ...slot.memberUids,
    for (final slot in schedule.slots.where((slot) => !slot.isExcluded))
      for (final assignment in slot.doubles) ...assignment.memberUids,
    for (final assignment in schedule.punishedAssignments)
      ...assignment.memberUids,
  }.where((uid) => uid.isNotEmpty).length;
}

String _formatDate(String dateKey) {
  final parts = dateKey.split('-');
  if (parts.length != 3) return dateKey;
  return '${parts[2]}/${parts[1]}/${parts[0]}';
}
