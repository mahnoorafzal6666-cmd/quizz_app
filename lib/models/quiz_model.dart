import 'package:cloud_firestore/cloud_firestore.dart';
import 'question_model.dart';

class QuizModel {
  final String quizId;
  final String title;
  final String subject;
  final String targetClass;
  final int timerDuration;
  final List<QuestionModel> questions;
  final DateTime scheduledStartTime;

  QuizModel({
    required this.quizId,
    required this.title,
    required this.subject,
    required this.targetClass,
    required this.timerDuration,
    required this.questions,
    required this.scheduledStartTime,
  });

  // 🔥 Helper: Poore quiz ke total possible marks calculate karne ke liye
  // Agar Sawal 1 mein 2 sahi options hain aur Sawal 2 mein 1, to total 3 marks honge.
  int get totalPossibleMarks {
    int total = 0;
    for (var q in questions) {
      total += q.correctOptionIndices.length;
    }
    return total;
  }

  Map<String, dynamic> toMap() {
    return {
      'quizId': quizId,
      'title': title,
      'subject': subject,
      'targetClass': targetClass,
      'timerDuration': timerDuration,
      'questions': questions.map((q) => q.toMap()).toList(),
      'scheduledStartTime': scheduledStartTime.toIso8601String(),
    };
  }

  factory QuizModel.fromMap(Map<dynamic, dynamic> map, [String? id]) {
    DateTime parsedDate;
    var rawDate = map['scheduledStartTime'];

    if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.parse(rawDate);
    } else {
      parsedDate = DateTime.now();
    }

    return QuizModel(
      quizId: id ?? map['quizId'] ?? '',
      title: map['title'] ?? '',
      subject: map['subject'] ?? 'General',
      targetClass: map['targetClass'] ?? '',
      timerDuration: (map['timerDuration'] ?? 0).toInt(),
      scheduledStartTime: parsedDate,
      questions: (map['questions'] as List? ?? [])
          .map((q) => QuestionModel.fromMap(q as Map<dynamic, dynamic>))
          .toList(),
    );
  }
}
