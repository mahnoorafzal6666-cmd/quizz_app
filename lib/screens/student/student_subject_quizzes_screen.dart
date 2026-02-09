// ignore_for_file: avoid_print
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../../models/quiz_model.dart';
import '../../models/user_model.dart';
import '../../services/database_service.dart';
import 'quiz_play_screen.dart';
import 'result_screen.dart'; // Ensure this is imported

class StudentSubjectQuizzesScreen extends StatefulWidget {
  final String subjectName;
  final UserModel user;

  const StudentSubjectQuizzesScreen({
    super.key,
    required this.subjectName,
    required this.user,
  });

  @override
  State<StudentSubjectQuizzesScreen> createState() =>
      _StudentSubjectQuizzesScreenState();
}

class _StudentSubjectQuizzesScreenState
    extends State<StudentSubjectQuizzesScreen> {
  final DatabaseService _db = DatabaseService();
  late Timer _periodicTimer;
  late Stream<List<QuizModel>> _quizStream;
  late Box _quizBox;

  @override
  void initState() {
    super.initState();
    _quizBox = Hive.box('local_quizzes');
    _quizStream = _db.getQuizzesBySubject(
      widget.user.classID ?? "",
      widget.subjectName,
    );

    _periodicTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _periodicTimer.cancel();
    super.dispose();
  }

  Future<void> _loadQuizToHive(QuizModel quiz) async {
    var connectivityResult = await (Connectivity().checkConnectivity());
    if (connectivityResult == ConnectivityResult.none) {
      _showMsg("Net nahi hai! Load karne ke liye internet chahiye.");
      return;
    }

    try {
      await _quizBox.put(quiz.quizId, quiz.toMap());
      _showMsg(
        "Quiz '${quiz.title}' load ho gaya! Ab aap offline bhi de sakte hain.",
      );
    } catch (e) {
      _showMsg("Error loading quiz: $e");
    }
  }

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Text("${widget.subjectName} Quizzes"),
        backgroundColor: Colors.blueAccent,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<QuizModel>>(
        stream: _quizStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text("Abhi koi quiz nahi hai yahan."));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: snapshot.data!.length,
            itemBuilder: (context, index) {
              return _buildQuizStatusTile(snapshot.data![index]);
            },
          );
        },
      ),
    );
  }

  Widget _buildQuizStatusTile(QuizModel quiz) {
    String submissionId =
        "${widget.user.rollNo.replaceAll(' ', '_')}_${quiz.quizId}";
    bool isLoadedLocally = _quizBox.containsKey(quiz.quizId);

    return StreamBuilder<DocumentSnapshot>(
      key: ValueKey(submissionId),
      stream: FirebaseFirestore.instance
          .collection('submissions')
          .doc(submissionId)
          .snapshots(),
      builder: (context, subSnapshot) {
        bool isSubmitted = subSnapshot.hasData && subSnapshot.data!.exists;
        DateTime now = DateTime.now();
        DateTime startTime = quiz.scheduledStartTime;
        DateTime expiryTime = startTime.add(
          Duration(minutes: quiz.timerDuration),
        );

        bool isExpired = now.isAfter(expiryTime);
        bool isUpcoming = now.isBefore(startTime);
        bool isLive = now.isAfter(startTime) && now.isBefore(expiryTime);

        String statusText = "START";
        Color statusColor = Colors.blueAccent;
        String subtitle = "Duration: ${quiz.timerDuration} mins";
        VoidCallback? onTap;

        // --- LOGIC FOR DIFFERENT STATES ---

        if (isSubmitted) {
          // 🟢 CASE 1: QUIZ SUBMITTED (REVIEW MODE)
          statusText = "REVIEW";
          statusColor = Colors.green;
          var subData = subSnapshot.data!.data() as Map<String, dynamic>?;
          subtitle =
              "Score: ${subData?['score'] ?? 0} / ${subData?['totalQuestions'] ?? 0}";

          onTap = () {
            // Firestore se answers map (String keys) ko wapas int keys mein badalna
            Map<int, List<int>> studentAnswers = {};
            if (subData != null && subData['answers'] != null) {
              (subData['answers'] as Map).forEach((key, value) {
                studentAnswers[int.parse(key)] = List<int>.from(value);
              });
            }

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ResultScreen(
                  score: subData?['score'] ?? 0,
                  totalPossibleMarks: quiz.totalPossibleMarks,
                  questions: quiz.questions,
                  studentAnswersMap: studentAnswers,
                ),
              ),
            );
          };
        } else if (isExpired) {
          // 🔴 CASE 2: EXPIRED / ABSENT (REVIEW MODE WITH 0 MARKS)
          statusText = "REVIEW";
          statusColor = Colors.redAccent;
          subtitle = "Time Over (Absent)";

          onTap = () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ResultScreen(
                  score: 0,
                  totalPossibleMarks: quiz.totalPossibleMarks,
                  questions: quiz.questions,
                  studentAnswersMap: const {}, // Empty map for absent students
                ),
              ),
            );
          };
        } else if (isUpcoming) {
          // 🟠 CASE 3: UPCOMING (LOAD LOGIC)
          statusText = isLoadedLocally ? "LOADED ✅" : "LOAD QUIZ";
          statusColor = isLoadedLocally ? Colors.teal : Colors.orange;
          subtitle = "Starts at ${DateFormat('hh:mm a').format(startTime)}";
          onTap = isLoadedLocally ? null : () => _loadQuizToHive(quiz);
        } else if (isLive) {
          // 🔵 CASE 4: LIVE (START QUIZ)
          statusText = "START";
          statusColor = Colors.blueAccent;
          onTap = () async {
            var connectivityResult = await (Connectivity().checkConnectivity());
            if (!isLoadedLocally &&
                connectivityResult == ConnectivityResult.none) {
              _showMsg(
                "Internet chahiye! Aapne quiz pehle load nahi kiya tha.",
              );
              return;
            }

            QuizModel finalQuiz = isLoadedLocally
                ? QuizModel.fromMap(_quizBox.get(quiz.quizId))
                : quiz;

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => QuizPlayScreen(
                  quiz: finalQuiz,
                  userName: widget.user.name,
                  rollNo: widget.user.rollNo,
                ),
              ),
            );
          };
        }

        return Card(
          elevation: 0,
          margin: const EdgeInsets.symmetric(vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            title: Text(
              quiz.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: Text(
                subtitle,
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            trailing: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor, width: 1.5),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
