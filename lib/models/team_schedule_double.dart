class TeamScheduleDouble {
  const TeamScheduleDouble({required this.id, required this.memberUids});

  final String id;
  final List<String> memberUids;

  factory TeamScheduleDouble.fromMap(String id, Map<String, dynamic> data) {
    final memberUids = data['memberUids'];
    if (memberUids is! List ||
        memberUids.length != 2 ||
        memberUids.any((uid) => uid is! String) ||
        memberUids[0] == memberUids[1]) {
      throw const FormatException('dupla de horário inválida');
    }
    return TeamScheduleDouble(
      id: id,
      memberUids: memberUids.cast<String>(),
    );
  }
}
