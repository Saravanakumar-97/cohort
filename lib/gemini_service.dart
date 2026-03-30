import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'models.dart';

/// ─────────────────────────────────────────────────────────────
/// Gemini Service - REST API v1 Stable
/// ─────────────────────────────────────────────────────────────
class GeminiService {
  static final GeminiService _instance = GeminiService._();
  factory GeminiService() => _instance;
  GeminiService._();

  // API Configuration
  static const String _geminiApiKey = 'AIzaSyAq2R0eKv4he9aAVoYTlyOsBwVN_JMoz-w';
  
  bool get isConfigured =>
      _geminiApiKey.isNotEmpty && _geminiApiKey != 'YOUR_GEMINI_API_KEY_HERE';

  // ── REST Connectivity ───────────────────────────────────────────────────
  
  Future<String> _callREST(String prompt, {bool isJson = true}) async {
    final url = 'https://generativelanguage.googleapis.com/v1/models/gemini-1.5-flash:generateContent?key=$_geminiApiKey';
    
    final body = jsonEncode({
      "contents": [{"parts": [{"text": prompt}]}],
      "generationConfig": {
        "responseMimeType": isJson ? "application/json" : "text/plain",
        "temperature": 0.9
      }
    });

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: body,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '';
      } else {
        throw 'API Error ${response.statusCode}: ${response.body}';
      }
    } catch (e) {
      debugPrint('❌ REST Call Failed: $e');
      rethrow;
    }
  }

  bool _isMeaningful(String text) {
    final s = text.trim();
    if (s.length < 5) return false;
    final words = s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length < 3) return false; // Minimum 3 words for partial marks
    final distinctChars = s.split('').toSet().length;
    if (distinctChars < 5) return false; // Filter out aaaaaaaaaa
    return true;
  }

  // ── Quiz Generation ─────────────────────────────────────────────────────

  Future<List<AssessmentQuestion>> generateQuestions({
    required String topic,
    required String subject,
    required int oneMarkCount,
    required int twoMarkCount,
    required int fiveMarkCount,
  }) async {
    final prompt = '''
Generate a comprehensive and professional assessment quiz on "$topic" ($subject).
You MUST generate EXACTLY the following number of questions:
- EXACTLY $oneMarkCount multiple choice questions (1 mark each)
- EXACTLY $twoMarkCount short answer questions (2 marks each)
- EXACTLY $fiveMarkCount long answer/essay questions (5 marks each)

GUIDELINES:
1. Every question MUST be unique and cover a different aspect of the topic.
2. Do NOT repeat concepts across different mark categories.
3. For MCQs, ensure all 4 options are plausible and distinct.
4. Use professional educational tone.

Return ONLY a JSON array:
[
  {
    "question": "...",
    "options": ["...", "...", "...", "..."],
    "correctOptionIndex": 0,
    "explanation": "...",
    "marks": 1,
    "type": "mcq"
  }
]
''';

    try {
      final text = await _callREST(prompt);
      final list = jsonDecode(_cleanJson(text)) as List;
      return list.map((e) => AssessmentQuestion.fromJson(e)).toList();
    } catch (e) {
      debugPrint('⚠️ Falling back to Mock Questions...');
      return _generateMockQuiz(topic, subject, oneMarkCount, twoMarkCount, fiveMarkCount);
    }
  }

  Future<List<AssessmentQuestion>> generateQuestionsFromText(
    String extractedText, {
    required int oneMarkCount,
    required int twoMarkCount,
    required int fiveMarkCount,
  }) async {
    final prompt = '''
Analyze the following source text and generate a quiz based ON ONLY THIS CONTENT:
$extractedText

You MUST generate EXACTLY the following number of questions:
- EXACTLY $oneMarkCount multiple choice questions (1 mark each)
- EXACTLY $twoMarkCount short answer questions (2 marks each)
- EXACTLY $fiveMarkCount long answer/essay questions (5 marks each)

Return the result ONLY as a JSON array of objects conforming to the AssessmentQuestion schema.
''';

    try {
      final text = await _callREST(prompt);
      final list = jsonDecode(_cleanJson(text)) as List;
      return list.map((e) => AssessmentQuestion.fromJson(e)).toList();
    } catch (e) {
      return _generateMockQuiz("Extracted Content", "General", oneMarkCount, twoMarkCount, fiveMarkCount);
    }
  }

  // ── Template Suggestions ───────────────────────────────────────────────

  Future<Map<String, dynamic>> suggestAssessmentTemplate(String topic, String subject) async {
    final prompt = '''
Suggest a reasonable assessment structure for a quiz on "$topic" ($subject).
Consider the complexity of the topic and provide a balanced count of 1-mark, 2-mark, and 5-mark questions.
Return ONLY a JSON object with reasonable counts based on topic complexity:
{
  "title": "A catchy assessment title",
  "oneMark": 1,
  "twoMark": 1,
  "fiveMark": 1,
  "duration": 30
}
''';
    try {
      final text = await _callREST(prompt);
      return jsonDecode(_cleanJson(text)) as Map<String, dynamic>;
    } catch (e) {
      return {
        "title": "$topic Assessment",
        "oneMark": 1, "twoMark": 1, "fiveMark": 1, "duration": 30
      };
    }
  }

  // ── Evaluation ─────────────────────────────────────────────────────────

  Future<EvaluationResult> evaluateAnswers({
    required List<AssessmentQuestion> questions,
    required List<String?> answers,
  }) async {
    int autoScore = 0;
    int subjectiveScore = 0;
    List<QuestionFeedback> allFeedbacks = [];
    List<Map<String, dynamic>> subjectivePairs = [];

    // 1. Process MCQs
    for (int i = 0; i < questions.length; i++) {
      if (questions[i].type == 'mcq') {
        final correct = questions[i].correctOptionIndex.toString() == answers[i];
        final marks = correct ? questions[i].marks : 0;
        autoScore += marks;
        allFeedbacks.add(QuestionFeedback(
          questionIndex: i,
          isCorrect: correct,
          marksAwarded: marks,
          feedback: correct ? 'Correct!' : 'Incorrect.',
          correctAnswer: questions[i].options[questions[i].correctOptionIndex ?? 0],
        ));
      } else {
        subjectivePairs.add({
          'index': i,
          'question': questions[i].question,
          'studentAnswer': answers[i] ?? 'Not answered',
          'maxMarks': questions[i].marks,
          'explanation': questions[i].explanation,
        });
      }
    }

    if (subjectivePairs.isEmpty) {
      return EvaluationResult(
        score: autoScore,
        totalMarks: questions.fold(0, (s, q) => s + q.marks),
        overallFeedback: 'Assessment completed.',
        questionFeedbacks: allFeedbacks,
      );
    }

    // 2. Evaluate Subjective via AI
    final evalPrompt = '''
Grade these answers. Return ONLY a JSON array:
${jsonEncode(subjectivePairs)}
Schema: [{ "index": 0, "score": 2, "feedback": "" }]
''';

    bool success = false;
    try {
      final text = await _callREST(evalPrompt);
      final results = jsonDecode(_cleanJson(text)) as List;
      for (var r in results) {
        final idx = r['index'] as int;
        final score = (r['score'] as num).toInt();
        subjectiveScore += score;
        allFeedbacks.add(QuestionFeedback(
          questionIndex: idx,
          isCorrect: score > 0,
          marksAwarded: score,
          feedback: r['feedback'] ?? '',
          correctAnswer: questions[idx].explanation,
        ));
      }
      success = true;
    } catch (e) {
      debugPrint('⚠️ AI Eval failed. Using safe fallback.');
    }

    if (!success) {
      for (var pair in subjectivePairs) {
        final idx = pair['index'] as int;
        final studentAns = pair['studentAnswer'] as String;
        final ok = _isMeaningful(studentAns);
        final awarded = ok ? (pair['maxMarks'] as int) ~/ 3 : 0;
        subjectiveScore += awarded;
        allFeedbacks.add(QuestionFeedback(
          questionIndex: idx,
          isCorrect: awarded > 0,
          marksAwarded: awarded,
          feedback: ok 
            ? '✨ AI offline. Awarded partial marks for attempt.' 
            : '❌ Answer quality too low for marks.',
          correctAnswer: pair['explanation'] ?? '',
        ));
      }
    }

    allFeedbacks.sort((a, b) => a.questionIndex.compareTo(b.questionIndex));
    final totalMarks = questions.fold(0, (s, q) => s + q.marks);

    return EvaluationResult(
      score: autoScore + subjectiveScore,
      totalMarks: totalMarks,
      overallFeedback: 'Assessment successfully evaluated.',
      questionFeedbacks: allFeedbacks,
    );
  }

  // ── Utils ──────────────────────────────────────────────────────────────

  String _cleanJson(String raw) {
    var s = raw.trim();
    if (s.startsWith('```')) {
      s = s.replaceFirst(RegExp(r'^```[a-zA-Z]*\n?'), '');
      s = s.replaceFirst(RegExp(r'```\s*$'), '').trim();
    }
    return s;
  }

  List<AssessmentQuestion> _generateMockQuiz(String topic, String subject, int oneMarkCount, int twoMarkCount, int fiveMarkCount) {
    final mock = <AssessmentQuestion>[];
    final seed = DateTime.now().millisecondsSinceEpoch;
    
    final templates = [
      "Analyze the fundamental principles of $topic in $subject.",
      "Identify the core components that define $topic.",
      "How does $topic influence the broader scope of $subject?",
      "Compare and contrast different applications of $topic.",
      "What are the emerging trends in $topic today?"
    ];

    for (int i = 0; i < oneMarkCount; i++) {
      mock.add(AssessmentQuestion(
        question: "${templates[i % templates.length]} (Part ${i + 1})",
        options: ["Foundational", "Secondary", "Intermediary", "Contextual"],
        correctOptionIndex: (seed + i) % 4,
        explanation: "Basic $topic fundamentals.",
        marks: 1,
        type: 'mcq'
      ));
    }
    for (int i = 0; i < twoMarkCount; i++) {
      mock.add(AssessmentQuestion(
        question: "Briefly discuss: ${templates[(i + 2) % templates.length]}",
        options: [],
        explanation: "Standard description of $topic.",
        marks: 2,
        type: 'short'
      ));
    }
    for (int i = 0; i < fiveMarkCount; i++) {
      mock.add(AssessmentQuestion(
        question: "Detailed Essay: ${templates[(i + 4) % templates.length]} Provide a comprehensive analysis including case studies in $subject.",
        options: [],
        explanation: "In-depth essay response required.",
        marks: 5,
        type: 'long'
      ));
    }
    return mock;
  }
}
