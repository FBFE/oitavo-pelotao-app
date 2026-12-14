import 'package:cloud_firestore/cloud_firestore.dart';

int serviceSlotCount(int intervalHours) {
  if (intervalHours != 1 && intervalHours != 2) {
    throw ArgumentError.value(intervalHours, 'intervalHours');
  }
  return 24 ~/ intervalHours;
}

String serviceDateKey(DateTime date) {
  final normalized = DateTime(date.year, date.month, date.day);
  return '${normalized.year.toString().padLeft(4, '0')}-'
      '${normalized.month.toString().padLeft(2, '0')}-'
      '${normalized.day.toString().padLeft(2, '0')}';
}

DateTime currentServiceDate([DateTime? now]) {
  final current = now ?? DateTime.now();
  final today = DateTime(current.year, current.month, current.day);
  return current.hour < 6 ? today.subtract(const Duration(days: 1)) : today;
}

bool isServiceScheduleExpired(String dateKey, [DateTime? now]) {
  final serviceDate = DateTime.tryParse(dateKey);
  if (serviceDate == null || serviceDateKey(serviceDate) != dateKey) {
    throw FormatException('data da escala inválida: $dateKey');
  }
  final expiresAt = DateTime(
    serviceDate.year,
    serviceDate.month,
    serviceDate.day + 1,
    6,
  );
  return !(now ?? DateTime.now()).isBefore(expiresAt);
}

String formatServiceTime(int minuteOffset) {
  final minutesInDay = (minuteOffset + 6 * 60) % (24 * 60);
  final hour = minutesInDay ~/ 60;
  final minute = minutesInDay % 60;
  return '${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';
}

String formatServiceRange(int startMinute, int endMinute) {
  return '${formatServiceTime(startMinute)} às '
      '${formatServiceTime(endMinute)}';
}

class ServiceDouble {
  const ServiceDouble({required this.teamId, required this.memberUids});

  final String teamId;
  final List<String> memberUids;

  factory ServiceDouble.fromMap(Map<String, dynamic> data) {
    final teamId = data['teamId'];
    final memberUids = data['memberUids'];
    if (teamId is! String || memberUids is! List) {
      throw const FormatException('dobra de serviço inválida');
    }
    return ServiceDouble(teamId: teamId, memberUids: memberUids.cast<String>());
  }

  Map<String, dynamic> toMap() => {'teamId': teamId, 'memberUids': memberUids};
}

class TemporaryScheduleMember {
  const TemporaryScheduleMember({
    required this.id,
    required this.fullName,
    required this.qra,
  });

  final String id;
  final String fullName;
  final String qra;

  String get uid => 'temp:$id';

  factory TemporaryScheduleMember.fromMap(Map<String, dynamic> data) {
    final id = data['id'];
    final fullName = data['fullName'];
    final qra = data['qra'];
    if (id is! String || fullName is! String || qra is! String) {
      throw const FormatException('integrante temporário inválido');
    }
    return TemporaryScheduleMember(id: id, fullName: fullName, qra: qra);
  }

  Map<String, dynamic> toMap() => {'id': id, 'fullName': fullName, 'qra': qra};
}

class ServiceSlot {
  const ServiceSlot({
    required this.startMinute,
    required this.endMinute,
    required this.memberUids,
    this.doubles = const [],
    this.isExcluded = false,
  });

  final int startMinute;
  final int endMinute;
  final List<String> memberUids;
  final List<ServiceDouble> doubles;
  final bool isExcluded;

  ServiceSlot copyWith({
    List<String>? memberUids,
    List<ServiceDouble>? doubles,
    bool? isExcluded,
  }) {
    return ServiceSlot(
      startMinute: startMinute,
      endMinute: endMinute,
      memberUids: memberUids ?? this.memberUids,
      doubles: doubles ?? this.doubles,
      isExcluded: isExcluded ?? this.isExcluded,
    );
  }

  factory ServiceSlot.fromMap(Map<String, dynamic> data) {
    final startMinute = data['startMinute'];
    final endMinute = data['endMinute'];
    final memberUids = data['memberUids'];
    final doubles = data['doubles'];
    final isExcluded = data['isExcluded'];
    if (startMinute is! int ||
        endMinute is! int ||
        memberUids is! List ||
        doubles is! List ||
        (isExcluded != null && isExcluded is! bool)) {
      throw const FormatException('horário da escala inválido');
    }
    return ServiceSlot(
      startMinute: startMinute,
      endMinute: endMinute,
      memberUids: memberUids.cast<String>(),
      doubles: doubles
          .map(
            (item) =>
                ServiceDouble.fromMap(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
      isExcluded: isExcluded as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
    'startMinute': startMinute,
    'endMinute': endMinute,
    'memberUids': memberUids,
    'doubles': doubles.map((assignment) => assignment.toMap()).toList(),
    'isExcluded': isExcluded,
  };
}

class PunishedAssignment {
  const PunishedAssignment({
    required this.startMinute,
    required this.endMinute,
    required this.memberUids,
  });

  final int startMinute;
  final int endMinute;
  final List<String> memberUids;

  factory PunishedAssignment.fromMap(Map<String, dynamic> data) {
    final startMinute = data['startMinute'];
    final endMinute = data['endMinute'];
    final memberUids = data['memberUids'];
    if (startMinute is! int || endMinute is! int || memberUids is! List) {
      throw const FormatException('horário de punido inválido');
    }
    return PunishedAssignment(
      startMinute: startMinute,
      endMinute: endMinute,
      memberUids: memberUids.cast<String>(),
    );
  }

  Map<String, dynamic> toMap() => {
    'startMinute': startMinute,
    'endMinute': endMinute,
    'memberUids': memberUids,
  };
}

class ServiceSchedule {
  const ServiceSchedule({
    required this.dateKey,
    required this.city,
    required this.intervalHours,
    required this.p1Uid,
    required this.slots,
    required this.punishedAssignments,
    this.temporaryMembers = const [],
  });

  final String dateKey;
  final String city;
  final int intervalHours;
  final String p1Uid;
  final List<ServiceSlot> slots;
  final List<PunishedAssignment> punishedAssignments;
  final List<TemporaryScheduleMember> temporaryMembers;

  factory ServiceSchedule.empty({
    required String dateKey,
    required String teamP1Uid,
    String city = 'Alta Floresta - MT',
    int intervalHours = 2,
  }) {
    final slotMinutes = intervalHours * 60;
    return ServiceSchedule(
      dateKey: dateKey,
      city: city,
      intervalHours: intervalHours,
      p1Uid: teamP1Uid,
      slots: [
        for (var index = 0; index < serviceSlotCount(intervalHours); index++)
          ServiceSlot(
            startMinute: index * slotMinutes,
            endMinute: (index + 1) * slotMinutes,
            memberUids: const [],
          ),
      ],
      punishedAssignments: const [],
      temporaryMembers: const [],
    );
  }

  factory ServiceSchedule.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (data == null) {
      throw const FormatException('escala não encontrada');
    }
    final dateKey = data['dateKey'];
    final city = data['city'];
    final intervalHours = data['intervalHours'];
    final p1Uid = data['p1Uid'];
    final slots = data['slots'];
    final punishedAssignments = data['punishedAssignments'];
    final temporaryMembers = data['temporaryMembers'];
    if (dateKey is! String ||
        city is! String ||
        intervalHours is! int ||
        p1Uid is! String ||
        slots is! List ||
        punishedAssignments is! List ||
        (temporaryMembers != null && temporaryMembers is! List)) {
      throw const FormatException('dados da escala inválidos');
    }
    return ServiceSchedule(
      dateKey: dateKey,
      city: city,
      intervalHours: intervalHours,
      p1Uid: p1Uid,
      slots: slots
          .map(
            (item) =>
                ServiceSlot.fromMap(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
      punishedAssignments: punishedAssignments
          .map(
            (item) => PunishedAssignment.fromMap(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      temporaryMembers: (temporaryMembers as List? ?? const [])
          .map(
            (item) => TemporaryScheduleMember.fromMap(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
    );
  }

  ServiceSchedule copyWith({
    String? city,
    int? intervalHours,
    String? p1Uid,
    List<ServiceSlot>? slots,
    List<PunishedAssignment>? punishedAssignments,
    List<TemporaryScheduleMember>? temporaryMembers,
  }) {
    return ServiceSchedule(
      dateKey: dateKey,
      city: city ?? this.city,
      intervalHours: intervalHours ?? this.intervalHours,
      p1Uid: p1Uid ?? this.p1Uid,
      slots: slots ?? this.slots,
      punishedAssignments: punishedAssignments ?? this.punishedAssignments,
      temporaryMembers: temporaryMembers ?? this.temporaryMembers,
    );
  }

  ServiceSchedule rotateFrom(
    ServiceSchedule previous, {
    required String p1Uid,
  }) {
    if (intervalHours != previous.intervalHours ||
        slots.length != previous.slots.length) {
      throw StateError(
        'Para continuar a escala, use a mesma duração de horário da escala anterior.',
      );
    }

    return copyWith(
      p1Uid: p1Uid,
      slots: [
        for (var index = 0; index < slots.length; index++)
          slots[index].copyWith(
            memberUids: previous
                .slots[(index - 1 + slots.length) % slots.length]
                .memberUids
                .where((uid) => !uid.startsWith('temp:'))
                .toList(),
            isExcluded: false,
          ),
      ],
      punishedAssignments: const [],
      temporaryMembers: const [],
    );
  }

  Map<String, dynamic> toMap() => {
    'dateKey': dateKey,
    'city': city,
    'intervalHours': intervalHours,
    'p1Uid': p1Uid,
    'slots': slots.map((slot) => slot.toMap()).toList(),
    'punishedAssignments': punishedAssignments
        .map((assignment) => assignment.toMap())
        .toList(),
    'temporaryMembers': temporaryMembers
        .map((member) => member.toMap())
        .toList(),
  };
}
