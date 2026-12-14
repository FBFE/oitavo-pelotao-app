import 'package:cloud_firestore/cloud_firestore.dart';

import 'team_member.dart';

class CourseDefinition {
  const CourseDefinition({
    required this.id,
    required this.name,
    required this.hours,
    required this.model,
  });

  final String id;
  final String name;
  final int hours;
  final CourseCalculationModel model;

  bool get hasAutomaticCalculation => model != CourseCalculationModel.none;

  String get formula => switch (model) {
    CourseCalculationModel.vcAndVf => '(VC1 × 2 + VF × 3) / 5',
    CourseCalculationModel.twoVcAndVf => '(VC1 × 2 + VC2 × 2 + VF × 3) / 7',
    CourseCalculationModel.none => 'Sem fórmula definida',
  };
}

enum CourseCalculationModel { vcAndVf, twoVcAndVf, none }

const courseCatalog = [
  CourseDefinition(
    id: 'metodologia_pesquisa',
    name: 'Metodologia de Pesquisa',
    hours: 45,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'tecnicas_gerais_policiamento',
    name: 'Técnicas Gerais de Policiamento (TGP)',
    hours: 45,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'pop_1',
    name: 'Procedimento Operacional Padrão 1 (POP) (com monitor)',
    hours: 60,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'pop_2',
    name: 'Procedimento Operacional Padrão 2 (POP) (com monitor)',
    hours: 75,
    model: CourseCalculationModel.twoVcAndVf,
  ),
  CourseDefinition(
    id: 'tiro_policial',
    name: 'Tiro Policial (com monitor)',
    hours: 100,
    model: CourseCalculationModel.twoVcAndVf,
  ),
  CourseDefinition(
    id: 'sobrevivencia_policial',
    name: 'Sobrevivência Policial (com monitor)',
    hours: 45,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'tecnicas_controle_submissao',
    name: 'Noções em Técnicas de Controle e Submissão (com monitor)',
    hours: 60,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'impo',
    name: 'Instrumentos de Menor Potencial Ofensivo (IMPO)',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'termo_circunstanciado',
    name: 'Termo Circunstanciado de Ocorrência',
    hours: 45,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'direito_penal_processual',
    name: 'Direito Penal e Direito Processual Penal',
    hours: 60,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'legislacao_penal_extravagante',
    name: 'Legislação Penal Extravagante',
    hours: 60,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'direito_penal_militar',
    name: 'Direito Penal Militar e Direito Processual Penal Militar',
    hours: 60,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'direito_constitucional_administrativo',
    name: 'Direito Constitucional e Direito Administrativo',
    hours: 45,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'legislacao_policial_militar',
    name: 'Legislação Policial Militar',
    hours: 45,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'direito_administrativo_disciplinar',
    name: 'Direito Administrativo Disciplinar Militar',
    hours: 45,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'cultura_cotidiano_policial',
    name: 'Cultura e Cotidiano Policial Militar (com monitor)',
    hours: 60,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'gestao_integrada',
    name: 'Gestão Integrada e Sistemas de Segurança Pública',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'inteligencia_seguranca',
    name: 'Inteligência de Segurança Pública',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'policia_comunitaria',
    name: 'Polícia Comunitária',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'policiamento_transito',
    name: 'Policiamento de Trânsito',
    hours: 65,
    model: CourseCalculationModel.twoVcAndVf,
  ),
  CourseDefinition(
    id: 'educacao_policiamento_ambiental',
    name: 'Educação e Policiamento Ambiental',
    hours: 45,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'policiamento_ambiente_rural',
    name: 'Policiamento em Ambiente Rural (com monitor)',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'pop_3',
    name: 'Procedimento Operacional Padrão 3 (POP) da PMMT',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'pop_4',
    name: 'Procedimento Operacional Padrão 4 (POP) da PMMT',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'criminologia_sociologia',
    name: 'Criminologia e Sociologia do Crime',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'criminalistica',
    name: 'Criminalística',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'atendimento_pre_hospitalar',
    name: 'Atendimento Pré-Hospitalar (com monitor)',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'emergencias_traumas',
    name: 'Emergências e Traumas',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'tecnologias_sistemas',
    name: 'Tecnologias, Sistemas Informatizados e Telecomunicações',
    hours: 45,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'educacao_fisica_75',
    name: 'Educação Física',
    hours: 75,
    model: CourseCalculationModel.twoVcAndVf,
  ),
  CourseDefinition(
    id: 'direitos_humanos',
    name: 'Direitos Humanos e Relações Étnico-Raciais',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'relacoes_interpessoais',
    name: 'Relações Interpessoais e Qualidade de Vida',
    hours: 45,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'pop_5',
    name: 'Procedimento Operacional Padrão 5 (POP) da PMMT',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'pop_6',
    name: 'Procedimento Operacional Padrão 6 (POP) da PMMT',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'pratica_profissional',
    name: 'Prática Profissional Supervisionada',
    hours: 60,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'libras',
    name: 'Libras',
    hours: 30,
    model: CourseCalculationModel.vcAndVf,
  ),
  CourseDefinition(
    id: 'atividades_complementares',
    name: 'Atividades Complementares',
    hours: 48,
    model: CourseCalculationModel.none,
  ),
  CourseDefinition(
    id: 'curso_agente_transito_ead',
    name: 'Curso de Formação de Agente de Trânsito (EaD-EPT)',
    hours: 200,
    model: CourseCalculationModel.none,
  ),
  CourseDefinition(
    id: 'trabalho_conclusao_curso',
    name: 'Trabalho de Conclusão de Curso (TCC)',
    hours: 12,
    model: CourseCalculationModel.none,
  ),
];

class CourseScores {
  const CourseScores({this.vc1, this.vc2, this.vf});

  final double? vc1;
  final double? vc2;
  final double? vf;

  factory CourseScores.fromMap(Map<String, dynamic> data) {
    if (data.keys.any((key) => !{'vc1', 'vc2', 'vf'}.contains(key))) {
      throw const FormatException('nota salva em formato inválido');
    }

    double? score(String key) {
      final value = data[key];
      if (value == null) return null;
      if (value is! num ||
          !value.toDouble().isFinite ||
          value < 0 ||
          value > 10) {
        throw const FormatException('nota salva em formato inválido');
      }
      return value.toDouble();
    }

    return CourseScores(vc1: score('vc1'), vc2: score('vc2'), vf: score('vf'));
  }

  Map<String, dynamic> toMap() => {
    if (vc1 != null) 'vc1': vc1,
    if (vc2 != null) 'vc2': vc2,
    if (vf != null) 'vf': vf,
  };
}

double calculateCourseGrade(CourseDefinition course, CourseScores scores) {
  if (!course.hasAutomaticCalculation) return 0;
  if (scores.vc1 == null || scores.vf == null) return 0;

  return switch (course.model) {
    CourseCalculationModel.vcAndVf => (scores.vc1! * 2 + scores.vf! * 3) / 5,
    CourseCalculationModel.twoVcAndVf =>
      scores.vc2 == null
          ? 0
          : (scores.vc1! * 2 + scores.vc2! * 2 + scores.vf! * 3) / 7,
    CourseCalculationModel.none => 0,
  };
}

String courseSituation(CourseDefinition course, CourseScores scores) {
  final hasAnyRelevantScore = switch (course.model) {
    CourseCalculationModel.vcAndVf => scores.vc1 != null || scores.vf != null,
    CourseCalculationModel.twoVcAndVf =>
      scores.vc1 != null || scores.vc2 != null || scores.vf != null,
    CourseCalculationModel.none =>
      scores.vc1 != null || scores.vc2 != null || scores.vf != null,
  };
  if (!hasAnyRelevantScore) return 'Não cursada';
  if (!course.hasAutomaticCalculation) return 'Em andamento';

  final hasAllRequiredScores =
      scores.vc1 != null &&
      scores.vf != null &&
      (course.model != CourseCalculationModel.twoVcAndVf || scores.vc2 != null);
  if (!hasAllRequiredScores) return 'Em andamento';

  final grade = calculateCourseGrade(course, scores);
  if (grade == 0) return 'Não cursada';
  if (grade > 7) return 'Aprovado';
  return 'Reprovado';
}

double calculateCourseAverage(Map<String, CourseScores> scoresByCourse) {
  final approvedGrades = courseCatalog
      .where((course) => course.hasAutomaticCalculation)
      .map(
        (course) => calculateCourseGrade(
          course,
          scoresByCourse[course.id] ?? const CourseScores(),
        ),
      )
      .where((grade) => grade > 7)
      .toList();

  if (approvedGrades.isEmpty) return 0;
  return approvedGrades.reduce((sum, grade) => sum + grade) /
      approvedGrades.length;
}

String formatCourseGrade(double value, {int decimalPlaces = 2}) =>
    value.toStringAsFixed(decimalPlaces).replaceAll('.', ',');

Map<String, CourseScores> courseScoresFromMap(Object? raw) {
  if (raw is! Map) {
    throw const FormatException('notas salvas em formato inválido');
  }

  final scores = <String, CourseScores>{};
  for (final entry in raw.entries) {
    if (entry.key is! String || entry.value is! Map) {
      throw const FormatException('notas salvas em formato inválido');
    }
    scores[entry.key as String] = CourseScores.fromMap(
      Map<String, dynamic>.from(entry.value as Map),
    );
  }
  return scores;
}

class CourseRankingSnapshot {
  const CourseRankingSnapshot({
    required this.uid,
    required this.average,
    required this.previousAverage,
    this.updatedAt,
  });

  final String uid;
  final double average;
  final double previousAverage;
  final DateTime? updatedAt;

  factory CourseRankingSnapshot.fromMap(String uid, Map<String, dynamic> data) {
    final average = data['average'];
    final previousAverage = data['previousAverage'];
    final updatedAtValue = data['updatedAt'];
    if (average is! num ||
        previousAverage is! num ||
        !average.toDouble().isFinite ||
        !previousAverage.toDouble().isFinite ||
        average < 0 ||
        average > 10 ||
        previousAverage < 0 ||
        previousAverage > 10 ||
        (updatedAtValue != null && updatedAtValue is! Timestamp)) {
      throw const FormatException('data de atualização inválida');
    }
    return CourseRankingSnapshot(
      uid: uid,
      average: average.toDouble(),
      previousAverage: previousAverage.toDouble(),
      updatedAt: (updatedAtValue as Timestamp?)?.toDate(),
    );
  }
}

class RankedCourseMember {
  const RankedCourseMember({
    required this.member,
    required this.position,
    required this.average,
    required this.positionChange,
  });

  final TeamMember member;
  final int position;
  final double average;
  final int positionChange;
}

List<RankedCourseMember> rankCourseMembers({
  required List<TeamMember> members,
  required List<CourseRankingSnapshot> snapshots,
}) {
  final currentAverages = {
    for (final snapshot in snapshots) snapshot.uid: snapshot.average,
  };
  CourseRankingSnapshot? latestSnapshot;
  for (final snapshot in snapshots) {
    final snapshotTime = snapshot.updatedAt;
    if (snapshotTime == null) continue;
    final latestTime = latestSnapshot?.updatedAt;
    if (latestTime == null ||
        snapshotTime.isAfter(latestTime) ||
        (snapshotTime.isAtSameMomentAs(latestTime) &&
            snapshot.uid.compareTo(latestSnapshot!.uid) > 0)) {
      latestSnapshot = snapshot;
    }
  }

  final previousAverages = Map<String, double>.from(currentAverages);
  if (latestSnapshot != null) {
    previousAverages[latestSnapshot.uid] = latestSnapshot.previousAverage;
  }

  List<TeamMember> orderedByAverage(Map<String, double> averages) {
    return [...members]..sort((first, second) {
      final scoreOrder = (averages[second.uid] ?? 0).compareTo(
        averages[first.uid] ?? 0,
      );
      if (scoreOrder != 0) return scoreOrder;
      final qraOrder = first.qra.compareTo(second.qra);
      return qraOrder != 0 ? qraOrder : first.uid.compareTo(second.uid);
    });
  }

  final previousOrder = orderedByAverage(previousAverages);
  final previousPositions = <String, int>{
    for (var index = 0; index < previousOrder.length; index++)
      previousOrder[index].uid: index + 1,
  };
  final currentOrder = orderedByAverage(currentAverages);
  return [
    for (var index = 0; index < currentOrder.length; index++)
      RankedCourseMember(
        member: currentOrder[index],
        position: index + 1,
        average: currentAverages[currentOrder[index].uid] ?? 0,
        positionChange:
            (previousPositions[currentOrder[index].uid] ?? index + 1) -
            index -
            1,
      ),
  ];
}
