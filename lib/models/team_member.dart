import 'package:cloud_firestore/cloud_firestore.dart';

const serviceTeamNames = [
  'ALFA',
  'BRAVO',
  'CHARLIE',
  'DELTA',
  'ECHO',
  'FOXTROT',
];

class TeamMember {
  const TeamMember({
    required this.uid,
    required this.fullName,
    required this.qra,
    required this.teamId,
  });

  final String uid;
  final String fullName;
  final String qra;
  final String teamId;

  factory TeamMember.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final fullName = data?['fullName'];
    final qra = data?['qra'];
    final teamId = data?['teamId'];
    if (fullName is! String || qra is! String || teamId is! String) {
      throw const FormatException('dados públicos do usuário ausentes');
    }

    return TeamMember(
      uid: document.id,
      fullName: fullName,
      qra: qra,
      teamId: teamId,
    );
  }

  Map<String, dynamic> toMap() {
    return {'fullName': fullName, 'qra': qra, 'teamId': teamId};
  }
}
