import 'package:flutter/material.dart';
import '../../models/question_model.dart';

class ResultScreen extends StatelessWidget {
  final int score;
  final int totalPossibleMarks;
  final List<QuestionModel> questions;
  final Map<int, List<int>> studentAnswersMap;

  const ResultScreen({
    super.key,
    required this.score,
    required this.totalPossibleMarks,
    required this.questions,
    required this.studentAnswersMap,
  });

  @override
  Widget build(BuildContext context) {
    double percentage = totalPossibleMarks > 0
        ? (score / totalPossibleMarks) * 100
        : 0;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "Performance Review",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        automaticallyImplyLeading: false,
        backgroundColor: Colors.blueAccent,
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Score Summary Section
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(30),
              decoration: const BoxDecoration(
                color: Colors.blueAccent,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(40),
                  bottomRight: Radius.circular(40),
                ),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: Colors.white24,
                    child: Text(
                      "${percentage.toInt()}%",
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    percentage >= 50 ? "Well Done!" : "Keep Learning!",
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    "Marks: $score / $totalPossibleMarks",
                    style: const TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
              child: ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: questions.length,
                itemBuilder: (context, qIndex) {
                  var q = questions[qIndex];
                  var studentChoices = studentAnswersMap[qIndex] ?? [];

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 5,
                        ),
                        child: Text(
                          "Q${qIndex + 1}: ${q.questionText}",
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      ...List.generate(q.options.length, (optIndex) {
                        bool isCorrect = q.correctOptionIndices.contains(
                          optIndex,
                        );
                        bool wasSelected = studentChoices.contains(optIndex);

                        // --- UI Logic Colors ---
                        Color bgColor = Colors.transparent;
                        Color borderColor = Colors.grey.shade200;
                        IconData icon = Icons.circle_outlined;
                        Color iconColor = Colors.grey.shade400;

                        if (isCorrect && wasSelected) {
                          // Correct & Picked by Student
                          bgColor = Colors.green.withOpacity(0.15);
                          borderColor = Colors.green;
                          icon = Icons.check_circle;
                          iconColor = Colors.green;
                        } else if (isCorrect && !wasSelected) {
                          // Correct but Student Missed it
                          bgColor = Colors.green.withOpacity(0.03);
                          borderColor = Colors.green.withOpacity(0.4);
                          icon = Icons.check_circle_outline;
                          iconColor = Colors.green.withOpacity(0.5);
                        } else if (!isCorrect && wasSelected) {
                          // Wrong but Student Picked it
                          bgColor = Colors.red.withOpacity(0.1);
                          borderColor = Colors.red;
                          icon = Icons.cancel;
                          iconColor = Colors.red;
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: bgColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor, width: 1.5),
                          ),
                          child: Row(
                            children: [
                              Icon(icon, size: 22, color: iconColor),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  q.options[optIndex],
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: isCorrect
                                        ? Colors.green.shade900
                                        : (wasSelected
                                              ? Colors.red.shade900
                                              : Colors.black87),
                                    fontWeight: (isCorrect || wasSelected)
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const Divider(height: 30),
                    ],
                  );
                },
              ),
            ),

            // Finish Button
            Padding(
              padding: const EdgeInsets.all(20),
              child: ElevatedButton(
                onPressed: () =>
                    Navigator.popUntil(context, (route) => route.isFirst),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 55),
                  backgroundColor: Colors.blueAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: const Text(
                  "EXIT REVIEW",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
