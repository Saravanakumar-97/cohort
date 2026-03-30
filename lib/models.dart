// ── Data Models ────────────────────────────────────────────────────────────

class AssessmentQuestion {
  final String question;
  final List<String> options;
  final int? correctOptionIndex;
  final String explanation;
  final int marks;
  final String type; // 'mcq' | 'short' | 'long'

  AssessmentQuestion({
    required this.question,
    required this.options,
    this.correctOptionIndex,
    required this.explanation,
    required this.marks,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
    'question'           : question,
    'options'            : options,
    'correctOptionIndex' : correctOptionIndex,
    'explanation'        : explanation,
    'marks'              : marks,
    'type'               : type,
  };

  factory AssessmentQuestion.fromJson(Map<String, dynamic> j) =>
      AssessmentQuestion(
        question           : j['question']           ?? '',
        options            : List<String>.from(j['options'] ?? []),
        correctOptionIndex : j['correctOptionIndex'],
        explanation        : j['explanation']        ?? '',
        marks              : j['marks']              ?? 1,
        type               : j['type']               ?? 'mcq',
      );
}

class EvaluationResult {
  final int score;
  final int totalMarks;
  final String overallFeedback;
  final List<QuestionFeedback> questionFeedbacks;

  EvaluationResult({
    required this.score,
    required this.totalMarks,
    required this.overallFeedback,
    required this.questionFeedbacks,
  });

  double get percentage => totalMarks > 0 ? (score / totalMarks) * 100 : 0;

  String get grade {
    final p = percentage;
    if (p >= 90) return 'A+';
    if (p >= 80) return 'A';
    if (p >= 70) return 'B';
    if (p >= 60) return 'C';
    if (p >= 50) return 'D';
    return 'F';
  }
}

class QuestionFeedback {
  final int questionIndex;
  final bool isCorrect;
  final int marksAwarded;
  final String feedback;
  final String correctAnswer;

  QuestionFeedback({
    required this.questionIndex,
    required this.isCorrect,
    required this.marksAwarded,
    required this.feedback,
    required this.correctAnswer,
  });
}
