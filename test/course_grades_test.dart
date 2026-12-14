import 'package:flutter_test/flutter_test.dart';
import 'package:oitavo_pelotao_app/models/course_grades.dart';
import 'package:oitavo_pelotao_app/models/team_member.dart';

void main() {
  test(
    'applies the two CFSD calculation models and ignores methodology VC2',
    () {
      final methodology = courseCatalog.firstWhere(
        (course) => course.id == 'metodologia_pesquisa',
      );
      final physicalEducation = courseCatalog.firstWhere(
        (course) => course.id == 'educacao_fisica_75',
      );

      expect(
        calculateCourseGrade(
          methodology,
          const CourseScores(vc1: 8.75, vc2: 1, vf: 10),
        ),
        9.5,
      );
      expect(
        calculateCourseGrade(
          physicalEducation,
          const CourseScores(vc1: 10, vc2: 9.2, vf: 10),
        ),
        closeTo(9.77142857142857, 0.00000000000001),
      );
    },
  );

  test(
    'consolidates physical education and leaves three activities uncalculated',
    () {
      expect(
        courseCatalog.where((course) => course.name == 'Educação Física'),
        hasLength(1),
      );
      expect(
        courseCatalog
            .firstWhere((course) => course.id == 'educacao_fisica_75')
            .hours,
        75,
      );
      final methodology = courseCatalog.firstWhere(
        (course) => course.id == 'metodologia_pesquisa',
      );
      final pop2 = courseCatalog.firstWhere((course) => course.id == 'pop_2');
      expect(
        courseSituation(methodology, const CourseScores(vc1: 8)),
        'Em andamento',
      );
      expect(
        courseSituation(methodology, const CourseScores(vc2: 10)),
        'Não cursada',
      );
      expect(
        courseSituation(pop2, const CourseScores(vc1: 8, vf: 9)),
        'Em andamento',
      );
      final withoutFormula = courseCatalog.where(
        (course) => !course.hasAutomaticCalculation,
      );
      expect(withoutFormula, hasLength(3));
      for (final course in withoutFormula) {
        expect(
          courseSituation(course, const CourseScores(vc1: 10, vc2: 10, vf: 10)),
          'Em andamento',
        );
      }
      expect(
        courseSituation(withoutFormula.first, const CourseScores()),
        'Não cursada',
      );
    },
  );

  test(
    'uses the unrounded grade for status and averages approved courses only',
    () {
      final methodology = courseCatalog.firstWhere(
        (course) => course.id == 'metodologia_pesquisa',
      );
      final physicalEducation = courseCatalog.firstWhere(
        (course) => course.id == 'educacao_fisica_75',
      );
      final failedCourse = courseCatalog.firstWhere(
        (course) => course.id == 'tecnicas_gerais_policiamento',
      );
      final scores = {
        methodology.id: const CourseScores(vc1: 8.75, vc2: 10, vf: 10),
        physicalEducation.id: const CourseScores(vc1: 10, vc2: 9.2, vf: 10),
        failedCourse.id: const CourseScores(vc1: 7, vf: 7),
      };

      expect(
        courseSituation(failedCourse, const CourseScores(vc1: 7, vf: 7)),
        'Reprovado',
      );
      final justAbovePassing = calculateCourseGrade(
        failedCourse,
        const CourseScores(vc1: 7.00001, vf: 7.00001),
      );
      expect(formatCourseGrade(justAbovePassing), '7,00');
      expect(
        courseSituation(
          failedCourse,
          const CourseScores(vc1: 7.00001, vf: 7.00001),
        ),
        'Aprovado',
      );
      expect(calculateCourseAverage(scores), closeTo(9.635714285714285, 1e-12));
      expect(
        calculateCourseAverage({
          failedCourse.id: const CourseScores(vc1: 0, vf: 0),
          'atividades_complementares': const CourseScores(
            vc1: 10,
            vc2: 10,
            vf: 10,
          ),
        }),
        0,
      );
      expect(formatCourseGrade(9.635714285714285), '9,64');
      expect(
        formatCourseGrade(9.635714285714285, decimalPlaces: 10),
        '9,6357142857',
      );
    },
  );

  test(
    'reports rank movement against the ranking before the latest grade update',
    () {
      final methodology = courseCatalog.firstWhere(
        (course) => course.id == 'metodologia_pesquisa',
      );
      CourseScores score(double grade) => CourseScores(vc1: grade, vf: grade);

      final members = [
        const TeamMember(
          uid: 'a',
          fullName: 'Aluno A',
          qra: 'QRA A',
          teamId: 'ALFA',
        ),
        const TeamMember(
          uid: 'b',
          fullName: 'Aluno B',
          qra: 'QRA B',
          teamId: 'ALFA',
        ),
        const TeamMember(
          uid: 'c',
          fullName: 'Aluno C',
          qra: 'QRA C',
          teamId: 'ALFA',
        ),
      ];
      final ranking = rankCourseMembers(
        members: members,
        snapshots: [
          CourseRankingSnapshot(
            uid: 'a',
            average: calculateCourseAverage({methodology.id: score(10)}),
            previousAverage: calculateCourseAverage({methodology.id: score(8)}),
            updatedAt: DateTime(2026, 12, 14),
          ),
          CourseRankingSnapshot(
            uid: 'b',
            average: calculateCourseAverage({methodology.id: score(9)}),
            previousAverage: 0,
            updatedAt: DateTime(2026, 12, 13),
          ),
          CourseRankingSnapshot(
            uid: 'c',
            average: 0,
            previousAverage: 0,
            updatedAt: DateTime(2026, 12, 12),
          ),
        ],
      );

      expect(ranking.map((entry) => entry.member.uid), ['a', 'b', 'c']);
      expect(ranking.map((entry) => entry.positionChange), [1, -1, 0]);
    },
  );
}
