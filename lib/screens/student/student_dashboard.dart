// ignore_for_file: avoid_print, curly_braces_in_flow_control_structures
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../../services/auth_service.dart';
import '../../models/user_model.dart';
import '../../models/quiz_model.dart';
import 'student_subject_quizzes_screen.dart';
import 'quiz_play_screen.dart';
import 'result_screen.dart';

class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  final AuthService _auth = AuthService();
  UserModel? _currentUser;
  bool _isLoading = true;
  int _selectedIndex = 0;
  late Box _quizBox;

  // Individual quiz loading state
  final Map<String, bool> _processingQuizzes = {};

  @override
  void initState() {
    super.initState();
    _quizBox = Hive.box('local_quizzes');
    _loadUserData();
  }

  _loadUserData() async {
    try {
      String uid = FirebaseAuth.instance.currentUser!.uid;
      UserModel? user = await _auth.getUserData(uid);
      if (mounted) {
        setState(() {
          _currentUser = user;
          _isLoading = false;
        });
      }
      if (user != null && user.classID != null) {
        String topic = user.classID!.trim().replaceAll(' ', '_').toUpperCase();
        await FirebaseMessaging.instance.subscribeToTopic(topic);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- SAVE QUIZ OFFLINE ---
  Future<void> _loadQuizToHive(QuizModel quiz) async {
    String qId = quiz.quizId;
    setState(() => _processingQuizzes[qId] = true);

    var connectivityResult = await (Connectivity().checkConnectivity());
    if (connectivityResult == ConnectivityResult.none) {
      _showMsg("No Internet Connection!");
      setState(() => _processingQuizzes[qId] = false);
      return;
    }

    try {
      await _quizBox.put(qId, quiz.toMap());
      _showMsg("Quiz '${quiz.title}' saved offline!");
    } catch (e) {
      _showMsg("Error saving quiz: $e");
    }
    if (mounted) setState(() => _processingQuizzes[qId] = false);
  }

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _handleStartQuiz(QuizModel quiz) async {
    String qId = quiz.quizId;
    bool isLoadedLocally = _quizBox.containsKey(qId);
    setState(() => _processingQuizzes[qId] = true);

    var connectivityResult = await (Connectivity().checkConnectivity());
    if (!isLoadedLocally && connectivityResult == ConnectivityResult.none) {
      _showMsg("Internet required to start this quiz!");
      setState(() => _processingQuizzes[qId] = false);
      return;
    }

    await Future.delayed(const Duration(milliseconds: 400));
    QuizModel finalQuiz = isLoadedLocally
        ? QuizModel.fromMap(Map<String, dynamic>.from(_quizBox.get(qId)))
        : quiz;

    if (mounted) setState(() => _processingQuizzes[qId] = false);

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => QuizPlayScreen(
            quiz: finalQuiz,
            userName: _currentUser!.name,
            rollNo: _currentUser!.rollNo,
          ),
        ),
      );
    }
  }

  // --- HOME TAB ---
  Widget _buildHomeTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 10),
          child: Text(
            "Live & Upcoming Quizzes",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('quizzes')
                .where('targetClass', isEqualTo: _currentUser?.classID?.trim())
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(
                  child: Text("No quizzes found for your class."),
                );
              }
              List<QuizModel> quizzes = snapshot.data!.docs.map((doc) {
                return QuizModel.fromMap(doc.data() as Map<String, dynamic>);
              }).toList();
              quizzes.sort(
                (a, b) => b.scheduledStartTime.compareTo(a.scheduledStartTime),
              );

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                itemCount: quizzes.length,
                itemBuilder: (context, index) => _buildQuizCard(quizzes[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQuizCard(QuizModel quiz) {
    String subId =
        "${_currentUser?.rollNo.replaceAll(' ', '_')}_${quiz.quizId}";
    bool isProcessing = _processingQuizzes[quiz.quizId] ?? false;
    bool isLoadedLocally = _quizBox.containsKey(quiz.quizId);

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('submissions')
          .doc(subId)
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

        // UI Color & Text Logic
        Color themeColor = Colors.blueAccent;
        String btnText = "START";

        if (isSubmitted) {
          themeColor = Colors.green;
          btnText = "REVIEW";
        } else if (isExpired) {
          themeColor = Colors.redAccent;
          btnText = "REVIEW";
        } else if (isUpcoming) {
          themeColor = isLoadedLocally ? Colors.teal : Colors.orange;
          btnText = isLoadedLocally ? "LOADED" : "LOAD";
        }

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: themeColor.withOpacity(0.1),
                  child: Icon(
                    isUpcoming && !isLoadedLocally
                        ? Icons.cloud_download
                        : Icons.assignment_outlined,
                    color: themeColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        quiz.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        "Subject: ${quiz.subject}",
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // --- Date & Duration Row ---
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            size: 12,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            DateFormat('dd MMM').format(startTime),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Icon(Icons.timer, size: 12, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Text(
                            "${quiz.timerDuration}m",
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      QuizStatusLabel(
                        startTime: startTime,
                        expiryTime: expiryTime,
                        themeColor: themeColor,
                        isSubmitted: isSubmitted,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 95,
                  child: isProcessing
                      ? Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: themeColor,
                            ),
                          ),
                        )
                      : ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: themeColor,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            if (isSubmitted || isExpired) {
                              _navigateToResult(quiz, subSnapshot);
                            } else if (isLive) {
                              _handleStartQuiz(quiz);
                            } else if (isUpcoming) {
                              if (!isLoadedLocally) _loadQuizToHive(quiz);
                            }
                          },
                          child: Text(
                            btnText,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _navigateToResult(QuizModel quiz, AsyncSnapshot subSnapshot) {
    var subData = subSnapshot.data?.data() as Map<String, dynamic>?;
    Map<int, List<int>> studentAnswers = {};
    if (subData != null && subData['answers'] != null) {
      (subData['answers'] as Map).forEach(
        (k, v) => studentAnswers[int.parse(k)] = List<int>.from(v),
      );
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
  }

  // --- SUBJECT TAB ---
  Widget _buildSubjectsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            "My Subjects",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(child: _buildSubjectGrid()),
      ],
    );
  }

  Widget _buildSubjectGrid() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collectionGroup('teacher_subjects')
          .where('classes', arrayContains: _currentUser?.classID?.trim())
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        return GridView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 15,
            mainAxisSpacing: 15,
          ),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            var data =
                snapshot.data!.docs[index].data() as Map<String, dynamic>;
            String subject = data['name'] ?? "No Name";
            return InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => StudentSubjectQuizzesScreen(
                    subjectName: subject,
                    user: _currentUser!,
                  ),
                ),
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.folder, size: 60, color: Colors.amber),
                    const SizedBox(height: 8),
                    Text(
                      subject,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: const BoxDecoration(
        color: Colors.blueAccent,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(40),
          bottomRight: Radius.circular(40),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Hi, ${_currentUser?.name}!",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            "Roll No: ${_currentUser?.rollNo} | Class: ${_currentUser?.classID}",
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(_selectedIndex == 0 ? "Student Dashboard" : "My Subjects"),
        backgroundColor: Colors.blueAccent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _auth.signOut(),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _selectedIndex,
              children: [_buildHomeTab(), _buildSubjectsTab()],
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        selectedItemColor: Colors.blueAccent,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.book), label: "Subjects"),
        ],
      ),
    );
  }
}

// --- SUB-WIDGET FOR REAL-TIME STATUS UPDATES ---
class QuizStatusLabel extends StatefulWidget {
  final DateTime startTime;
  final DateTime expiryTime;
  final Color themeColor;
  final bool isSubmitted;

  const QuizStatusLabel({
    super.key,
    required this.startTime,
    required this.expiryTime,
    required this.themeColor,
    required this.isSubmitted,
  });

  @override
  State<QuizStatusLabel> createState() => _QuizStatusLabelState();
}

class _QuizStatusLabelState extends State<QuizStatusLabel> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    DateTime now = DateTime.now();
    String label = "Live Now";
    if (widget.isSubmitted)
      label = "Completed ✅";
    else if (now.isAfter(widget.expiryTime))
      label = "Time Ended";
    else if (now.isBefore(widget.startTime))
      label = "Starts: ${DateFormat('hh:mm a').format(widget.startTime)}";

    return Text(
      label,
      style: TextStyle(
        color: widget.themeColor,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
    );
  }
}
