import 'package:flutter/material.dart';
import '../models/quiz_model.dart';

class QuizTile extends StatelessWidget {
  final QuizModel quiz;
  final VoidCallback onTap;

  const QuizTile({super.key, required this.quiz, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: ListTile(
        leading: const Icon(Icons.quiz, color: Colors.blue),
        title: Text(
          quiz.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          "Questions: ${quiz.questions.length} | Time: ${quiz.timerDuration}s",
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }
}
