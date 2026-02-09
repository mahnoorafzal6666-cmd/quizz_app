// ignore_for_file: avoid_print
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/quiz_model.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 1. CREATE QUIZ
  Future<void> createQuiz(QuizModel quiz) async {
    try {
      await _db.collection('quizzes').doc(quiz.quizId).set(quiz.toMap());
      await _db.collection('notifications').add({
        'title': 'New Quiz Alert! 📝',
        'body':
            'A new quiz "${quiz.title}" has been scheduled for ${quiz.subject}.',
        'topic': quiz.targetClass.trim().replaceAll(' ', '_'),
        'scheduledTime': quiz.scheduledStartTime.toIso8601String(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      print("✅ Quiz Created!");
    } catch (e) {
      print("❌ Error: $e");
      rethrow;
    }
  }

  // 2. GET QUIZZES BY SUBJECT
  Stream<List<QuizModel>> getQuizzesBySubject(
    String classID,
    String subjectName,
  ) {
    return _db
        .collection('quizzes')
        .where('targetClass', isEqualTo: classID)
        .where('subject', isEqualTo: subjectName)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            return QuizModel.fromMap(
              // ignore: unnecessary_cast
              doc.data() as Map<String, dynamic>,
              doc.id,
            );
          }).toList();
        });
  }

  // 3. SUBMIT RESULT (With Answers Review Support)
  Future<void> submitQuiz({
    required String studentName,
    required String rollNo,
    required String quizId,
    required int score,
    required int totalQuestions,
    required Map<int, List<int>> answers, // 🔥 Student ke chune hue answers
  }) async {
    try {
      String submissionId = "${rollNo.replaceAll(' ', '_')}_$quizId";

      // Firestore Map keys strings honi chahiye, isliye hum int key ko string mein convert karenge
      Map<String, dynamic> convertedAnswers = answers.map(
        (key, value) => MapEntry(key.toString(), value),
      );

      await _db.collection('submissions').doc(submissionId).set({
        'studentName': studentName,
        'rollNo': rollNo,
        'quizId': quizId,
        'score': score,
        'totalQuestions': totalQuestions,
        'status': 'Present',
        'answers': convertedAnswers, // 🔥 Answers save ho rahe hain
        'timestamp': FieldValue.serverTimestamp(),
      });
      print("✅ Quiz Result Submitted!");
    } catch (e) {
      print("❌ Error submitting: $e");
    }
  }

  // 4. GET EXISTING RESULT (Review Mode ke liye data lane wala function)
  // Jab bacha quiz par click karega, hum ye data check karenge
  Future<Map<String, dynamic>?> getStudentResult(
    String rollNo,
    String quizId,
  ) async {
    try {
      String submissionId = "${rollNo.replaceAll(' ', '_')}_$quizId";
      DocumentSnapshot doc = await _db
          .collection('submissions')
          .doc(submissionId)
          .get();

      if (doc.exists) {
        return doc.data() as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      print("❌ Error fetching result: $e");
      return null;
    }
  }

  // 5. CHECK SUBMISSION STATUS (Stream for UI updates)
  Stream<bool> checkIfSubmitted(String rollNo, String quizId) {
    String submissionId = "${rollNo.replaceAll(' ', '_')}_$quizId";
    return _db
        .collection('submissions')
        .doc(submissionId)
        .snapshots()
        .map((doc) => doc.exists);
  }

  // 6. TEACHER SIDE RESULTS
  Stream<QuerySnapshot> getResultsForTeacher(String quizId) {
    return _db
        .collection('submissions')
        .where('quizId', isEqualTo: quizId)
        .snapshots();
  }
}
