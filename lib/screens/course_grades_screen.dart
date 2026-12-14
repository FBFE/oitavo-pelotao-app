import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/course_grades.dart';
import '../models/team_member.dart';
import '../models/user_profile.dart';
import '../services/course_grade_repository.dart';

class CourseGradesScreen extends StatefulWidget {
  const CourseGradesScreen({required this.profile, super.key});

  final UserProfile profile;

  @override
  State<CourseGradesScreen> createState() => _CourseGradesScreenState();
}

class _CourseGradesScreenState extends State<CourseGradesScreen> {
  final _repository = CourseGradeRepository();
  final _formKey = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  late final Future<DocumentSnapshot<Map<String, dynamic>>> _gradesFuture;
  Map<String, CourseScores> _scores = {};
  bool _initialized = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _gradesFuture = _repository.getGrades(widget.profile.uid);
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _initialize(Map<String, dynamic>? data) {
    if (_initialized) return;
    _scores = data == null ? {} : courseScoresFromMap(data['scores']);
    for (final course in courseCatalog) {
      final scores = _scores[course.id] ?? const CourseScores();
      _controllers['${course.id}.vc1'] = _controller(scores.vc1);
      if (course.model == CourseCalculationModel.twoVcAndVf ||
          course.id == 'metodologia_pesquisa' ||
          course.model == CourseCalculationModel.none) {
        _controllers['${course.id}.vc2'] = _controller(scores.vc2);
      }
      if (course.hasAutomaticCalculation ||
          course.model == CourseCalculationModel.none) {
        _controllers['${course.id}.vf'] = _controller(scores.vf);
      }
    }
    _initialized = true;
  }

  TextEditingController _controller(double? value) =>
      TextEditingController(text: value == null ? '' : '$value');

  double? _readScore(String courseId, String field) {
    final value = _controllers['$courseId.$field']!.text.trim();
    if (value.isEmpty) return null;
    final parsed = double.tryParse(value.replaceAll(',', '.'));
    if (parsed == null || parsed < 0 || parsed > 10 || !parsed.isFinite) {
      return null;
    }
    return parsed;
  }

  bool _isValidScoreInput(String? value) {
    if (value == null || value.trim().isEmpty) return true;
    final parsed = double.tryParse(value.trim().replaceAll(',', '.'));
    return parsed != null && parsed.isFinite && parsed >= 0 && parsed <= 10;
  }

  void _scoreChanged(String courseId, String field, String value) {
    final scores = _scores[courseId] ?? const CourseScores();
    final parsed = double.tryParse(value.trim().replaceAll(',', '.'));
    final score =
        parsed != null && parsed >= 0 && parsed <= 10 && parsed.isFinite
        ? parsed
        : null;
    setState(() {
      _scores[courseId] = CourseScores(
        vc1: field == 'vc1' ? score : scores.vc1,
        vc2: field == 'vc2' ? score : scores.vc2,
        vf: field == 'vf' ? score : scores.vf,
      );
    });
  }

  Future<void> _save() async {
    final allScoresValid = _controllers.values.every(
      (controller) => _isValidScoreInput(controller.text),
    );
    final visibleFieldsValid = _formKey.currentState!.validate();
    if (!allScoresValid || !visibleFieldsValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Corrija as notas para valores de 0 a 10.'),
        ),
      );
      return;
    }

    final scores = <String, CourseScores>{
      for (final course in courseCatalog)
        course.id: CourseScores(
          vc1: _readScore(course.id, 'vc1'),
          vc2: _controllers.containsKey('${course.id}.vc2')
              ? _readScore(course.id, 'vc2')
              : null,
          vf: _controllers.containsKey('${course.id}.vf')
              ? _readScore(course.id, 'vf')
              : null,
        ),
    };

    setState(() => _saving = true);
    try {
      await _repository.saveGrades(uid: widget.profile.uid, scores: scores);
      if (!mounted) return;
      setState(() {
        _scores = scores;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notas salvas com sucesso.')),
      );
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível salvar as notas (${error.code}).'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível salvar as notas: ${error.message}'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  int get _approvedCount => courseCatalog.where((course) {
    final grade = calculateCourseGrade(
      course,
      _scores[course.id] ?? const CourseScores(),
    );
    return course.hasAutomaticCalculation && grade > 7;
  }).length;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: _gradesFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _GradesProblem(
            message: 'Não foi possível carregar suas notas: ${snapshot.error}',
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        try {
          if (!_initialized) _initialize(snapshot.data?.data());
        } on FormatException catch (error) {
          return _GradesProblem(message: error.message);
        } on TypeError {
          return const _GradesProblem(
            message: 'As notas salvas estão em formato inválido.',
          );
        }

        return Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Levantamento de notas',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: const Color(0xFF1F3A32),
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Informe suas avaliações de 0 a 10. A nota final e a '
                        'situação são recalculadas enquanto você edita; '
                        'salve para atualizar sua posição no ranking.',
                      ),
                      const SizedBox(height: 20),
                      _AverageSummary(
                        average: calculateCourseAverage(_scores),
                        approvedCount: _approvedCount,
                        saving: _saving,
                        onSave: _save,
                      ),
                      const SizedBox(height: 20),
                      for (final course in courseCatalog)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _courseCard(course),
                        ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(_saving ? 'Salvando...' : 'Salvar notas'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _courseCard(CourseDefinition course) {
    final scores = _scores[course.id] ?? const CourseScores();
    final grade = calculateCourseGrade(course, scores);
    final situation = courseSituation(course, grade);
    final fields = <(String, String)>[
      ('vc1', 'VC1'),
      if (course.model == CourseCalculationModel.twoVcAndVf ||
          course.id == 'metodologia_pesquisa' ||
          course.model == CourseCalculationModel.none)
        (
          'vc2',
          course.id == 'metodologia_pesquisa' ? 'VC2 (não usada)' : 'VC2',
        ),
      if (course.hasAutomaticCalculation ||
          course.model == CourseCalculationModel.none)
        ('vf', 'VF'),
    ];

    return Card(
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Text(
          course.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${course.hours}h • ${formatCourseGrade(grade)} • $situation',
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              course.formula,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final fieldWidth = constraints.maxWidth >= 500 ? 150.0 : 100.0;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final (field, label) in fields)
                    SizedBox(
                      width: fieldWidth,
                      child: TextFormField(
                        controller: _controllers['${course.id}.$field'],
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
                        ],
                        decoration: InputDecoration(labelText: label),
                        validator: (value) =>
                            _isValidScoreInput(value) ? null : 'Use 0 a 10',
                        onChanged: (value) =>
                            _scoreChanged(course.id, field, value),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  course.hasAutomaticCalculation
                      ? 'Nota final: ${formatCourseGrade(grade)}'
                      : 'Nota final: sem cálculo automático',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              _SituationChip(situation: situation),
            ],
          ),
        ],
      ),
    );
  }
}

class CourseRankingScreen extends StatelessWidget {
  const CourseRankingScreen({required this.members, super.key});

  final List<TeamMember> members;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: CourseGradeRepository().watchAllGrades(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _GradesProblem(
            message:
                'Não foi possível carregar a classificação: ${snapshot.error}',
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        try {
          final grades = snapshot.data!.docs
              .map(
                (document) =>
                    CourseRankingSnapshot.fromMap(document.id, document.data()),
              )
              .toList();
          final ranking = rankCourseMembers(
            members: members,
            snapshots: grades,
          );
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Classificação do curso',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: const Color(0xFF1F3A32),
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Média das disciplinas aprovadas. A classificação '
                        'e as mudanças de posição são atualizadas ao salvar '
                        'novas notas.',
                      ),
                      const SizedBox(height: 20),
                      for (final entry in ranking)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _RankingCard(entry: entry),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        } on FormatException catch (error) {
          return _GradesProblem(message: error.message);
        } on TypeError {
          return const _GradesProblem(
            message: 'Os dados da classificação estão em formato inválido.',
          );
        }
      },
    );
  }
}

class _AverageSummary extends StatelessWidget {
  const _AverageSummary({
    required this.average,
    required this.approvedCount,
    required this.saving,
    required this.onSave,
  });

  final double average;
  final int approvedCount;
  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFE7ECE6),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.calculate_outlined, color: Color(0xFF1F3A32)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Média geral do curso'),
                Text(
                  '${formatCourseGrade(average)}  •  $approvedCount '
                  '${approvedCount == 1 ? 'disciplina aprovada' : 'disciplinas aprovadas'}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1F3A32),
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: saving ? null : onSave,
            icon: const Icon(Icons.save_outlined),
            label: Text(saving ? 'Salvando...' : 'Salvar'),
          ),
        ],
      ),
    );
  }
}

class _RankingCard extends StatelessWidget {
  const _RankingCard({required this.entry});

  final RankedCourseMember entry;

  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (entry.positionChange) {
      > 0 => (
        Icons.trending_up,
        const Color(0xFF2E7D32),
        'Subiu ${entry.positionChange} ${entry.positionChange == 1 ? 'posição' : 'posições'}',
      ),
      < 0 => (
        Icons.trending_down,
        const Color(0xFFC62828),
        'Desceu ${-entry.positionChange} ${entry.positionChange == -1 ? 'posição' : 'posições'}',
      ),
      _ => (Icons.horizontal_rule, const Color(0xFF626A64), 'Estável'),
    };

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE7ECE6),
          child: Text(
            '${entry.position}',
            style: const TextStyle(
              color: Color(0xFF1F3A32),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        title: Text(
          entry.member.qra,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: color)),
          ],
        ),
        trailing: Text(
          formatCourseGrade(entry.average, decimalPlaces: 10),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _SituationChip extends StatelessWidget {
  const _SituationChip({required this.situation});

  final String situation;

  @override
  Widget build(BuildContext context) {
    final color = switch (situation) {
      'Aprovado' => const Color(0xFF2E7D32),
      'Reprovado' => const Color(0xFFC62828),
      'Sem fórmula' => const Color(0xFF4E6175),
      _ => const Color(0xFF626A64),
    };
    return Chip(
      label: Text(situation),
      visualDensity: VisualDensity.compact,
      side: BorderSide.none,
      backgroundColor: color.withValues(alpha: 0.12),
      labelStyle: TextStyle(
        color: color,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
    );
  }
}

class _GradesProblem extends StatelessWidget {
  const _GradesProblem({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(message, textAlign: TextAlign.center),
    ),
  );
}
