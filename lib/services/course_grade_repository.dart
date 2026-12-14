import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/course_grades.dart';

class CourseGradeRepository {
  CourseGradeRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _gradeDocument(String uid) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection('courseGrades')
          .doc('current');

  DocumentReference<Map<String, dynamic>> _rankingDocument(String uid) =>
      _firestore.collection('courseRankings').doc(uid);

  Future<DocumentSnapshot<Map<String, dynamic>>> getGrades(String uid) =>
      _gradeDocument(uid).get();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchAllGrades() =>
      _firestore.collection('courseRankings').snapshots();

  Future<void> saveGrades({
    required String uid,
    required Map<String, CourseScores> scores,
  }) async {
    final gradeDocument = _gradeDocument(uid);
    final rankingDocument = _rankingDocument(uid);
    final average = calculateCourseAverage(scores);
    await _firestore.runTransaction((transaction) async {
      final currentDocument = await transaction.get(gradeDocument);
      final previousScores = currentDocument.exists
          ? courseScoresFromMap(currentDocument.data()?['scores'])
          : <String, CourseScores>{};
      final previousAverage = currentDocument.exists
          ? calculateCourseAverage(previousScores)
          : 0.0;

      transaction.set(gradeDocument, {
        'scores': {
          for (final entry in scores.entries) entry.key: entry.value.toMap(),
        },
        'previousScores': {
          for (final entry in previousScores.entries)
            entry.key: entry.value.toMap(),
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(rankingDocument, {
        'average': average,
        'previousAverage': previousAverage,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
