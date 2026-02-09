import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/quiz_model.dart';
import '../../models/question_model.dart';
import '../../services/database_service.dart';
import 'result_screen.dart';

class QuizPlayScreen extends StatefulWidget {
  final QuizModel quiz;
  final String userName;
  final String rollNo;

  const QuizPlayScreen({
    super.key,
    required this.quiz,
    required this.userName,
    required this.rollNo,
  });

  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen> {
  int _questionIndex = 0;
  double _totalScore = 0;
  late int _timeLeft;
  Timer? _timer;
  bool _isSubmitted = false;

  List<int> _selectedIndices = [];
  late List<QuestionModel> _shuffledQuestions;

  // Ismein hum student ke har question ke answers save kar rahe hain
  final Map<int, List<int>> _studentAnswersMap = {};

  @override
  void initState() {
    super.initState();

    _shuffledQuestions = List<QuestionModel>.from(widget.quiz.questions);
    _shuffledQuestions.shuffle();

    DateTime endTime = widget.quiz.scheduledStartTime.add(
      Duration(minutes: widget.quiz.timerDuration),
    );
    _timeLeft = endTime.difference(DateTime.now()).inSeconds;

    if (_timeLeft <= 0) {
      _submitResult();
    } else {
      _startTimer();
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timeLeft > 0) {
        setState(() => _timeLeft--);
      } else {
        _submitResult();
      }
    });
  }

  void _calculateAndNext() {
    var currentQuestion = _shuffledQuestions[_questionIndex];

    // Student ki selection map mein save karein (Review ke liye)
    _studentAnswersMap[_questionIndex] = List<int>.from(_selectedIndices);

    double questionScore = 0;
    for (int index in _selectedIndices) {
      if (currentQuestion.correctOptionIndices.contains(index)) {
        questionScore += 1.0;
      } else {
        questionScore -= 1.0;
      }
    }

    if (questionScore < 0) questionScore = 0;
    _totalScore += questionScore;

    if (_questionIndex < _shuffledQuestions.length - 1) {
      setState(() {
        _questionIndex++;
        _selectedIndices = [];
      });
    } else {
      _submitResult();
    }
  }

  void _submitResult() async {
    if (_isSubmitted) return;
    setState(() => _isSubmitted = true);
    _timer?.cancel();

    // 🔥 UPDATED: Ab hum student ke answers bhi bhej rahe hain
    await DatabaseService().submitQuiz(
      studentName: widget.userName,
      rollNo: widget.rollNo,
      quizId: widget.quiz.quizId,
      score: _totalScore.toInt(),
      totalQuestions: widget.quiz.totalPossibleMarks,
      answers: _studentAnswersMap, // Firestore review logic ke liye zaroori hai
    );

    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ResultScreen(
            score: _totalScore.toInt(),
            totalPossibleMarks: widget.quiz.totalPossibleMarks,
            questions: _shuffledQuestions,
            studentAnswersMap: _studentAnswersMap,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var q = _shuffledQuestions[_questionIndex];
    bool isMultiple = q.correctOptionIndices.length > 1;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.blueAccent,
        title: Text(
          "Time Left: ${_timeLeft ~/ 60}:${(_timeLeft % 60).toString().padLeft(2, '0')}",
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: (_questionIndex + 1) / _shuffledQuestions.length,
              backgroundColor: Colors.grey.shade200,
              color: Colors.blueAccent,
              minHeight: 8,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Question ${_questionIndex + 1}/${_shuffledQuestions.length}",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                if (isMultiple)
                  const Chip(
                    label: Text(
                      "Multiple Selection",
                      style: TextStyle(fontSize: 10, color: Colors.white),
                    ),
                    backgroundColor: Colors.orange,
                  ),
              ],
            ),
            const SizedBox(height: 15),
            Text(
              q.questionText,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const Text(
              "Correct +1 | Wrong -1",
              style: TextStyle(
                fontSize: 12,
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 25),
            Expanded(
              child: ListView.builder(
                itemCount: q.options.length,
                itemBuilder: (context, i) {
                  bool isSelected = _selectedIndices.contains(i);
                  return Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: isSelected
                            ? Colors.blueAccent
                            : Colors.grey.shade300,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    margin: const EdgeInsets.only(bottom: 12),
                    child: CheckboxListTile(
                      title: Text(q.options[i]),
                      value: isSelected,
                      activeColor: Colors.blueAccent,
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (bool? checked) {
                        setState(() {
                          if (checked == true) {
                            _selectedIndices.add(i);
                          } else {
                            _selectedIndices.remove(i);
                          }
                        });
                      },
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  onPressed: _selectedIndices.isEmpty
                      ? null
                      : _calculateAndNext,
                  child: Text(
                    _questionIndex < _shuffledQuestions.length - 1
                        ? "SAVE & NEXT"
                        : "SUBMIT QUIZ",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
