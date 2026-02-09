import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../models/question_model.dart';
import '../student/result_screen.dart';

class StudentResults extends StatefulWidget {
  final String quizId;
  final String quizTitle;
  final String targetClass;
  final List<QuestionModel> questions;

  const StudentResults({
    super.key,
    required this.quizId,
    required this.quizTitle,
    required this.targetClass,
    required this.questions,
  });

  @override
  State<StudentResults> createState() => _StudentResultsState();
}

class _StudentResultsState extends State<StudentResults> {
  String searchQuery = "";

  // 🔥 PDF Generation with Font Support & Error Handling
  Future<void> _generatePdf(
    List<DocumentSnapshot> students,
    Map<String, dynamic> submissionsMap,
    int totalMarks,
  ) async {
    try {
      final pdf = pw.Document();

      // Unicode characters (like special symbols) ko handle karne ke liye Google Font load kar rahe hain
      final font = await PdfGoogleFonts.nunitoRegular();
      final boldFont = await PdfGoogleFonts.nunitoBold();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          theme: pw.ThemeData.withFont(base: font, bold: boldFont),
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) {
            return [
              pw.Header(
                level: 0,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      "Quiz Report: ${widget.quizTitle}",
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text("Class: ${widget.targetClass}"),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              pw.TableHelper.fromTextArray(
                border: pw.TableBorder.all(
                  color: PdfColors.grey300,
                  width: 0.5,
                ),
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.blueAccent,
                ),
                cellHeight: 25,
                cellAlignments: {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.centerLeft,
                  2: pw.Alignment.center,
                  3: pw.Alignment.center,
                },
                headers: ['Roll#', 'Student Name', 'Score', 'Status'],
                data: students.map((doc) {
                  final data = doc.data() as Map<String, dynamic>? ?? {};
                  final String roll = data['rollNo']?.toString() ?? '--';
                  final String name = data['name']?.toString() ?? 'N/A';

                  bool present = submissionsMap.containsKey(roll);
                  int pdfScore = 0;

                  if (present && submissionsMap[roll]['answers'] != null) {
                    var ans = submissionsMap[roll]['answers'] as Map;
                    for (int i = 0; i < widget.questions.length; i++) {
                      List<int> correctList =
                          widget.questions[i].correctOptionIndices;
                      var studentAns = ans[i.toString()];
                      if (studentAns != null) {
                        List<int> studentList = List<int>.from(studentAns);
                        for (var idx in studentList) {
                          if (correctList.contains(idx))
                            pdfScore++;
                          else
                            pdfScore--;
                        }
                      }
                    }
                  }

                  if (pdfScore < 0) pdfScore = 0;
                  String status = present
                      ? ((pdfScore / (totalMarks > 0 ? totalMarks : 1) >= 0.5)
                            ? "PASS"
                            : "FAIL")
                      : "ABSENT";

                  return [
                    roll,
                    name,
                    present ? "$pdfScore/$totalMarks" : "--",
                    status,
                  ];
                }).toList(),
              ),
            ];
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
        name: '${widget.quizTitle}_Results',
      );
    } catch (e) {
      debugPrint("PDF Error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Plugin Error: Please RESTART the app fully."),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    int totalQuizMarks = 0;
    for (var q in widget.questions) {
      totalQuizMarks += q.correctOptionIndices.length;
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          widget.quizTitle,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.blueAccent,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .where('classID', isEqualTo: widget.targetClass)
                .snapshots(),
            builder: (context, userSnap) {
              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('submissions')
                    .where('quizId', isEqualTo: widget.quizId)
                    .snapshots(),
                builder: (context, subSnap) {
                  if (!userSnap.hasData || !subSnap.hasData)
                    return const SizedBox();

                  Map<String, dynamic> subsMap = {
                    for (var doc in subSnap.data!.docs)
                      (doc.data() as Map<String, dynamic>)['rollNo'].toString():
                          doc.data(),
                  };

                  return IconButton(
                    icon: const Icon(Icons.picture_as_pdf),
                    onPressed: () => _generatePdf(
                      userSnap.data!.docs,
                      subsMap,
                      totalQuizMarks,
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              onChanged: (value) =>
                  setState(() => searchQuery = value.toLowerCase()),
              decoration: InputDecoration(
                hintText: "Search student...",
                prefixIcon: const Icon(Icons.search, color: Colors.blueAccent),
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // --- Table Header ---
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 15),
            color: Colors.blueAccent.withOpacity(0.1),
            child: Row(
              children: const [
                Expanded(
                  flex: 1,
                  child: Text(
                    'R#',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blueAccent,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'Name',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blueAccent,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Center(
                    child: Text(
                      'Score',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blueAccent,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Center(
                    child: Text(
                      'Status',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blueAccent,
                      ),
                    ),
                  ),
                ),
                Expanded(flex: 1, child: SizedBox()),
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .where('classID', isEqualTo: widget.targetClass)
                  .snapshots(),
              builder: (context, studentSnapshot) {
                if (!studentSnapshot.hasData)
                  return const Center(child: CircularProgressIndicator());

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('submissions')
                      .where('quizId', isEqualTo: widget.quizId)
                      .snapshots(),
                  builder: (context, subSnapshot) {
                    if (!subSnapshot.hasData)
                      return const Center(child: CircularProgressIndicator());

                    Map<String, dynamic> submissionsMap = {
                      for (var doc in subSnapshot.data!.docs)
                        (doc.data() as Map<String, dynamic>)['rollNo']
                            .toString(): doc
                            .data(),
                    };

                    var filteredStudents = studentSnapshot.data!.docs.where((
                      doc,
                    ) {
                      String name =
                          (doc.data() as Map<String, dynamic>)['name']
                              ?.toString()
                              .toLowerCase() ??
                          "";
                      return name.contains(searchQuery);
                    }).toList();

                    return ListView.builder(
                      itemCount: filteredStudents.length,
                      itemBuilder: (context, index) {
                        var student =
                            filteredStudents[index].data()
                                as Map<String, dynamic>;
                        String roll = student['rollNo']?.toString() ?? '00';
                        bool isPresent = submissionsMap.containsKey(roll);
                        var result = submissionsMap[roll];

                        int score = 0;
                        if (isPresent && result['answers'] != null) {
                          var ansMap =
                              result['answers'] as Map<dynamic, dynamic>;
                          for (int i = 0; i < widget.questions.length; i++) {
                            List<int> correct =
                                widget.questions[i].correctOptionIndices;
                            List<int> sAns = List<int>.from(
                              ansMap[i.toString()] ?? [],
                            );
                            for (var s in sAns) {
                              if (correct.contains(s))
                                score++;
                              else
                                score--;
                            }
                          }
                        }
                        if (score < 0) score = 0;

                        double pct = totalQuizMarks > 0
                            ? (score / totalQuizMarks)
                            : 0.0;
                        bool pass = isPresent && pct >= 0.5;
                        Color sColor = isPresent
                            ? (pass ? Colors.green : Colors.red)
                            : Colors.red;

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 15,
                            horizontal: 15,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: Colors.grey.shade100),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 1,
                                child: Text(
                                  roll.length >= 2
                                      ? roll.substring(roll.length - 2)
                                      : roll,
                                  style: const TextStyle(color: Colors.grey),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  student['name'] ?? "N/A",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Center(
                                  child: Text(
                                    isPresent
                                        ? "$score / $totalQuizMarks"
                                        : "--",
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Center(
                                  child: Text(
                                    isPresent
                                        ? (pass ? "PASS" : "FAIL")
                                        : "ABS",
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: sColor,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 1,
                                child: isPresent
                                    ? GestureDetector(
                                        onTap: () => _navigateToReview(
                                          context,
                                          result,
                                          score,
                                          totalQuizMarks,
                                        ),
                                        child: const Icon(
                                          Icons.arrow_forward_ios,
                                          size: 14,
                                          color: Colors.blueAccent,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.block,
                                        size: 14,
                                        color: Colors.grey,
                                      ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToReview(
    BuildContext context,
    dynamic result,
    int score,
    int total,
  ) {
    Map<int, List<int>> answers = {};
    if (result['answers'] != null) {
      (result['answers'] as Map).forEach(
        (k, v) => answers[int.parse(k.toString())] = List<int>.from(v),
      );
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (c) => ResultScreen(
          score: score,
          totalPossibleMarks: total,
          questions: widget.questions,
          studentAnswersMap: answers,
        ),
      ),
    );
  }
}
