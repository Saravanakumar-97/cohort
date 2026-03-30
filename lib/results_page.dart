import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'models.dart';

class ResultsPage extends StatelessWidget {
  final EvaluationResult result;
  final List<AssessmentQuestion> questions;
  final List<String?> answers;
  final String assessmentTitle;
  final String studentName;

  const ResultsPage({
    super.key,
    required this.result,
    required this.questions,
    required this.answers,
    required this.assessmentTitle,
    required this.studentName,
  });

  Color get _gradeColor {
    final p = result.percentage;
    if (p >= 90) return const Color(0xFF1B5E20);
    if (p >= 70) return const Color(0xFF1A237E);
    if (p >= 50) return const Color(0xFFE65100);
    return const Color(0xFFC62828);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: CustomScrollView(
        slivers: [
          // ── Hero Result Header ────────────────────────────────────
          SliverAppBar(
            expandedHeight: 320, // Increased to prevent overflow
            pinned: true,
            backgroundColor: _gradeColor,
            foregroundColor: Colors.white,
            automaticallyImplyLeading: false,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_gradeColor, _gradeColor.withOpacity(0.7)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: SingleChildScrollView( // Added to prevent bottom overflow
                    physics: const NeverScrollableScrollPhysics(),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 20),
                        // Score ring
                        Stack(alignment: Alignment.center, children: [
                          SizedBox(
                            width: 110, height: 110,
                            child: CircularProgressIndicator(
                              value: result.percentage / 100,
                              strokeWidth: 10,
                              backgroundColor: Colors.white.withOpacity(0.2),
                              valueColor: const AlwaysStoppedAnimation(Colors.white),
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                          Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(result.grade,
                                style: GoogleFonts.outfit(
                                    color: Colors.white, fontSize: 30,
                                    fontWeight: FontWeight.w900)),
                            Text('${result.percentage.toStringAsFixed(0)}%',
                                style: GoogleFonts.outfit(
                                    color: Colors.white70, fontSize: 13)),
                          ]),
                        ]),
                        const SizedBox(height: 16),
                        Text(assessmentTitle,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.outfit(
                                color: Colors.white, fontSize: 18,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(
                          '${result.score} / ${result.totalMarks} Marks  ·  $studentName',
                          style: GoogleFonts.outfit(
                              color: Colors.white70, fontSize: 13)),
                        const SizedBox(height: 12),
                        // AI Feedback blurb
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(children: [
                              const Text('🤖', style: TextStyle(fontSize: 16)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(result.overallFeedback,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                        color: Colors.white, fontSize: 11,
                                        height: 1.4)),
                              ),
                            ]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Content ───────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stats row
                  _statsRow(),
                  const SizedBox(height: 24),

                  // Question-by-question review
                  _sectionTitle('Question Review'),
                  const SizedBox(height: 12),
                  ...List.generate(questions.length, (i) =>
                      _questionReviewCard(i)),

                  const SizedBox(height: 24),

                  // Done button
                  SizedBox(
                    width: double.infinity, height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.popUntil(
                          context, (r) => r.isFirst),
                      icon: const Icon(Icons.home_rounded),
                      label: Text('Back to Dashboard',
                          style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _gradeColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statsRow() => Row(children: [
        _statBox('Score', '${result.score}/${result.totalMarks}',
            Icons.score_outlined, const Color(0xFF3949AB)),
        const SizedBox(width: 12),
        _statBox('Grade', result.grade,
            Icons.grade_outlined, _gradeColor),
        const SizedBox(width: 12),
        _statBox('Correct',
            '${result.questionFeedbacks.where((f) => f.isCorrect).length}/${questions.length}',
            Icons.check_circle_outline, const Color(0xFF00695C)),
      ]);

  Widget _statBox(String label, String value, IconData icon, Color color) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Column(children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(value, style: GoogleFonts.outfit(
                fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 3),
            Text(label, style: GoogleFonts.outfit(
                fontSize: 11, color: Colors.grey.shade500)),
          ]),
        ),
      );

  Widget _sectionTitle(String t) => Text(t,
      style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.w700,
          color: const Color(0xFF1A1F36)));

  Widget _questionReviewCard(int i) {
    final q = questions[i];
    final feedback = result.questionFeedbacks
        .where((f) => f.questionIndex == i)
        .firstOrNull;
    final isCorrect  = feedback?.isCorrect ?? false;
    final awarded    = feedback?.marksAwarded ?? 0;
    final color      = isCorrect ? const Color(0xFF00695C) : Colors.redAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
        boxShadow: [BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header row
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(isCorrect ? Icons.check_circle : Icons.cancel,
                  color: color, size: 14),
              const SizedBox(width: 4),
              Text('$awarded / ${q.marks} marks',
                  style: GoogleFonts.outfit(
                      fontSize: 11, fontWeight: FontWeight.w700,
                      color: color)),
            ]),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('Q${i + 1}  ·  ${_typeLabel(q.type)}',
                style: GoogleFonts.outfit(
                    fontSize: 11, color: Colors.grey.shade500)),
          ),
        ]),
        const SizedBox(height: 12),

        // Question
        Text(q.question, style: GoogleFonts.outfit(
            fontSize: 14, fontWeight: FontWeight.w600,
            color: const Color(0xFF1A1F36), height: 1.4)),
        const SizedBox(height: 10),

        // Student answer
        if (answers[i] != null && answers[i]!.isNotEmpty) ...[
          _reviewRow('Your answer',
              q.type == 'mcq'
                  ? _mcqLabel(q, answers[i]!)
                  : answers[i]!,
              Colors.grey.shade700),
        ] else
          _reviewRow('Your answer', 'Not answered', Colors.grey),

        // Correct answer / feedback
        if (feedback != null && feedback.correctAnswer.isNotEmpty)
          _reviewRow('Correct answer', feedback.correctAnswer,
              const Color(0xFF00695C)),

        // AI Feedback
        if (feedback != null && feedback.feedback.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F6FA),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              const Text('🤖', style: TextStyle(fontSize: 14)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(feedback.feedback,
                    style: GoogleFonts.outfit(
                        fontSize: 12, color: Colors.grey.shade700,
                        height: 1.4)),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _reviewRow(String label, String value, Color valueColor) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: GoogleFonts.outfit(
                    fontSize: 12, color: Colors.grey.shade400)),
          ),
          Expanded(
            child: Text(value,
                style: GoogleFonts.outfit(
                    fontSize: 13, fontWeight: FontWeight.w500,
                    color: valueColor, height: 1.4)),
          ),
        ]),
      );

  String _mcqLabel(AssessmentQuestion q, String answer) {
    final idx = int.tryParse(answer);
    if (idx == null || idx >= q.options.length) return answer;
    return '${String.fromCharCode(65 + idx)}. ${q.options[idx]}';
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'mcq':   return 'MCQ';
      case 'short': return 'Short';
      default:      return 'Long';
    }
  }
}
