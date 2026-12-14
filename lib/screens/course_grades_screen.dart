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
                        'Preencha suas avaliações na tabela. Notas e situação '
                        'são atualizadas automaticamente; salve para publicar '
                        'sua média na classificação geral.',
                      ),
                      const SizedBox(height: 20),
                      _AverageSummary(
                        average: calculateCourseAverage(_scores),
                        approvedCount: _approvedCount,
                        saving: _saving,
                        onSave: _save,
                      ),
                      const SizedBox(height: 20),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columnSpacing: 20,
                            headingRowHeight: 54,
                            dataRowMinHeight: 74,
                            dataRowMaxHeight: 86,
                            headingRowColor: const WidgetStatePropertyAll(
                              Color(0xFFE7ECE6),
                            ),
                            columns: const [
                              DataColumn(
                                label: SizedBox(
                                  width: 250,
                                  child: Text('Disciplina'),
                                ),
                              ),
                              DataColumn(
                                numeric: true,
                                label: Text('Carga horária'),
                              ),
                              DataColumn(label: Text('VC1')),
                              DataColumn(label: Text('VC2')),
                              DataColumn(label: Text('VF')),
                              DataColumn(
                                numeric: true,
                                label: Text('Nota final'),
                              ),
                              DataColumn(label: Text('Situação')),
                            ],
                            rows: [
                              for (final course in courseCatalog)
                                _courseRow(course),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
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

  DataRow _courseRow(CourseDefinition course) {
    final scores = _scores[course.id] ?? const CourseScores();
    final grade = calculateCourseGrade(course, scores);
    final situation = courseSituation(course, scores);

    return DataRow(
      cells: [
        DataCell(
          SizedBox(
            width: 250,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  course.formula,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: const Color(0xFF626A64)),
                ),
              ],
            ),
          ),
        ),
        DataCell(Text('${course.hours} h')),
        DataCell(_scoreInput(course, 'vc1')),
        DataCell(
          _supportsScoreField(course, 'vc2')
              ? _scoreInput(course, 'vc2')
              : const _NotApplicableCell(),
        ),
        DataCell(
          _supportsScoreField(course, 'vf')
              ? _scoreInput(course, 'vf')
              : const _NotApplicableCell(),
        ),
        DataCell(
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              course.hasAutomaticCalculation ? formatCourseGrade(grade) : '—',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        DataCell(_SituationChip(situation: situation)),
      ],
    );
  }

  bool _supportsScoreField(CourseDefinition course, String field) {
    if (course.model == CourseCalculationModel.none) return true;
    if (field == 'vc1') return true;
    if (field == 'vf') return course.hasAutomaticCalculation;
    return course.model == CourseCalculationModel.twoVcAndVf ||
        course.id == 'metodologia_pesquisa';
  }

  Widget _scoreInput(CourseDefinition course, String field) {
    final label = field == 'vc2' && course.id == 'metodologia_pesquisa'
        ? 'Não usada'
        : '0–10';
    return SizedBox(
      width: 82,
      child: TextFormField(
        controller: _controllers['${course.id}.$field'],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
        ],
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          hintText: label,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 12,
          ),
        ),
        validator: (value) => _isValidScoreInput(value) ? null : 'Use 0 a 10',
        onChanged: (value) => _scoreChanged(course.id, field, value),
      ),
    );
  }
}

class CourseRankingScreen extends StatelessWidget {
  const CourseRankingScreen({
    required this.members,
    required this.currentUserId,
    super.key,
  });

  final List<TeamMember> members;
  final String currentUserId;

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
                        'Média das disciplinas aprovadas. As notas detalhadas '
                        'são privadas; esta tela compartilha somente o QRA, '
                        'a média e a movimentação no ranking.',
                      ),
                      const SizedBox(height: 20),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columnSpacing: 28,
                            headingRowHeight: 54,
                            dataRowMinHeight: 62,
                            headingRowColor: const WidgetStatePropertyAll(
                              Color(0xFFE7ECE6),
                            ),
                            columns: const [
                              DataColumn(numeric: true, label: Text('Posição')),
                              DataColumn(
                                label: SizedBox(width: 220, child: Text('QRA')),
                              ),
                              DataColumn(
                                numeric: true,
                                label: Text('Média geral'),
                              ),
                              DataColumn(label: Text('Movimentação')),
                            ],
                            rows: [
                              for (final entry in ranking)
                                DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        '${entry.position}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(entry.member.qra),
                                          if (entry.member.uid ==
                                              currentUserId) ...[
                                            const SizedBox(width: 8),
                                            const _CurrentUserTag(),
                                          ],
                                        ],
                                      ),
                                    ),
                                    DataCell(
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: Text(
                                          formatCourseGrade(
                                            entry.average,
                                            decimalPlaces: 10,
                                          ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    DataCell(_MovementCell(entry: entry)),
                                  ],
                                ),
                            ],
                          ),
                        ),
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

class _CurrentUserTag extends StatelessWidget {
  const _CurrentUserTag();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xFFE7ECE6),
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Text(
      'Você',
      style: TextStyle(
        color: Color(0xFF1F3A32),
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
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

class _MovementCell extends StatelessWidget {
  const _MovementCell({required this.entry});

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

    return SizedBox(
      width: 150,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _NotApplicableCell extends StatelessWidget {
  const _NotApplicableCell();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 82,
    child: Center(
      child: Text('—', style: TextStyle(color: Color(0xFF858B86))),
    ),
  );
}

class _SituationChip extends StatelessWidget {
  const _SituationChip({required this.situation});

  final String situation;

  @override
  Widget build(BuildContext context) {
    final color = switch (situation) {
      'Aprovado' => const Color(0xFF2E7D32),
      'Reprovado' => const Color(0xFFC62828),
      'Em andamento' => const Color(0xFF9A6700),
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
