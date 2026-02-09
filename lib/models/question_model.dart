class QuestionModel {
  final String questionText;
  final List<String> options;
  // Ab yahan aik index nahi balki poori list hogi sahi jawabat ki
  final List<int> correctOptionIndices;

  QuestionModel({
    required this.questionText,
    required this.options,
    required this.correctOptionIndices,
  });

  // Firestore aur Hive ke liye Map mein badalna
  Map<String, dynamic> toMap() {
    return {
      'questionText': questionText,
      'options': options,
      'correctOptionIndices': correctOptionIndices,
    };
  }

  // Map se data wapas model mein lana
  factory QuestionModel.fromMap(Map<dynamic, dynamic> map) {
    return QuestionModel(
      questionText: map['questionText'] ?? '',
      options: List<String>.from(map['options'] ?? []),
      // List ko sahi tarah se parse karna
      correctOptionIndices: List<int>.from(map['correctOptionIndices'] ?? []),
    );
  }
}
