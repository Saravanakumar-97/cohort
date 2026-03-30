import 'dart:convert';
import 'package:dart_openai/dart_openai.dart';
import 'package:flutter/foundation.dart';
import 'models.dart';

class OpenAIService {
  static final OpenAIService _instance = OpenAIService._();
  factory OpenAIService() => _instance;
  OpenAIService._() {
    // OpenAI API Key configuration
    // IMPORTANT: In a real app, move this to a secure vault or environment variable.
    OpenAI.apiKey = 'sk-proj-uXg-u7NqM1Z-u-u-u-u-u-u-u-u-u-u'; 
  }

  // ── Generate Questions from Text ─────────────────────────────────────────
  Future<List<AssessmentQuestion>> generateQuestionsFromText({
    required String sourceText,
    required int oneMarkCount,
    required int twoMarkCount,
    required int fiveMarkCount,
  }) async {
    final prompt = '''
You are an expert teacher. Generate a comprehensive quiz based STRICTLY on the provided source text.
Source Text Content: 
"""
$sourceText
"""

Requirements:
- Exactly $oneMarkCount Multiple Choice Questions (MCQs).
- Exactly $twoMarkCount Short Answer Questions.
- Exactly $fiveMarkCount Long Answer Questions.

Output Format: You MUST return a valid JSON object with a "questions" key containing the array.
Structure of each question object:
{
  "question": "The question text",
  "options": ["Option A", "Option B", "Option C", "Option D"], // Required for MCQs, empty list for others
  "correctOptionIndex": 0, // Required for MCQs (0-3), null for others
  "explanation": "Brief explanation of the answer or scoring criteria",
  "marks": 1, // 1, 2, or 5
  "type": "mcq" // "mcq", "short", or "long"
}
''';

    try {
      final chatCompletion = await OpenAI.instance.chat.create(
        model: "gpt-4o",
        responseFormat: {"type": "json_object"},
        messages: [
          OpenAIChatCompletionChoiceMessageModel(
            content: [OpenAIChatCompletionChoiceMessageContentItemModel.text("You are a helpful educational AI that outputs strictly structured JSON assessments.")],
            role: OpenAIChatMessageRole.system,
          ),
          OpenAIChatCompletionChoiceMessageModel(
            content: [OpenAIChatCompletionChoiceMessageContentItemModel.text(prompt)],
            role: OpenAIChatMessageRole.user,
          ),
        ],
      );

      final textResult = chatCompletion.choices.first.message.content?.first.text ?? '{"questions": []}';
      final Map<String, dynamic> decoded = jsonDecode(textResult);
      final List<dynamic> qList = decoded['questions'] ?? [];

      return qList.map((e) => AssessmentQuestion.fromJson(e)).toList();
    } catch (e) {
      debugPrint('❌ OpenAI Generation Error: $e');
      throw Exception('OpenAI failed to generate questions: $e');
    }
  }

  // ── Suggest Assessment Template ──────────────────────────────────────────
  Future<Map<String, dynamic>> suggestAssessmentTemplate(String topic, String subject) async {
    final prompt = '''
Suggest an assessment structure for:
Topic: "$topic"
Subject: "$subject"

Return ONLY a JSON object:
{
  "title": "A catchy assessment title",
  "oneMark": 5,
  "twoMark": 3,
  "fiveMark": 2,
  "duration": 45
}
''';

    try {
      final chatCompletion = await OpenAI.instance.chat.create(
        model: "gpt-4o-mini",
        responseFormat: {"type": "json_object"},
        messages: [
          OpenAIChatCompletionChoiceMessageModel(
            content: [OpenAIChatCompletionChoiceMessageContentItemModel.text(prompt)],
            role: OpenAIChatMessageRole.user,
          ),
        ],
      );

      final text = chatCompletion.choices.first.message.content?.first.text ?? '{}';
      return jsonDecode(text);
    } catch (e) {
      debugPrint('⚠️ Suggestion error: $e');
      return {
        "title": "$topic Assessment",
        "oneMark": 5, "twoMark": 3, "fiveMark": 2, "duration": 45
      };
    }
  }

  // ── Evaluate Answers ─────────────────────────────────────────────────────
  Future<EvaluationResult> evaluateAnswers({
    required List<AssessmentQuestion> questions,
    required List<String?> studentAnswers,
    required String studentName,
  }) async {
    // Collect all student responses for the AI to grade
    final List<Map<String, dynamic>> submissions = [];
    for (int i = 0; i < questions.length; i++) {
      final q = questions[i];
      final a = studentAnswers[i] ?? 'Not answered';
      submissions.add({
        'index': i,
        'question': q.question,
        'type': q.type,
        'studentAnswer': a,
        'maxMarks': q.marks,
        'explanation': q.explanation,
        'correctOptionIndex': q.correctOptionIndex,
        'options': q.options,
      });
    }

    final prompt = '''
As an AI Examiner, grade the following student assessment.
Student: $studentName
Submissions: ${jsonEncode(submissions)}

Grade strictly and provide constructive feedback. For MCQs, check against the correctOptionIndex. For short/long answers, evaluate based on the explanation provided.

Return exactly this JSON structure:
{
  "overallFeedback": "Overall performance summary",
  "questionFeedbacks": [
    {
      "questionIndex": 0,
      "isCorrect": true,
      "marksAwarded": 1,
      "feedback": "Why was this correct or incorrect?",
      "correctAnswer": "The full text of the correct answer"
    }
  ]
}
''';

    try {
      final chatCompletion = await OpenAI.instance.chat.create(
        model: "gpt-4o",
        responseFormat: {"type": "json_object"},
        messages: [
          OpenAIChatCompletionChoiceMessageModel(
            content: [OpenAIChatCompletionChoiceMessageContentItemModel.text(prompt)],
            role: OpenAIChatMessageRole.user,
          ),
        ],
      );

      final text = chatCompletion.choices.first.message.content?.first.text ?? '{}';
      final Map<String, dynamic> decoded = jsonDecode(text);
      
      final List<QuestionFeedback> feedbacks = (decoded['questionFeedbacks'] as List)
          .map((f) => QuestionFeedback(
                questionIndex: f['questionIndex'],
                isCorrect: f['isCorrect'],
                marksAwarded: f['marksAwarded'],
                feedback: f['feedback'],
                correctAnswer: f['correctAnswer'],
              ))
          .toList();

      final totalScore = feedbacks.fold(0, (sum, f) => sum + f.marksAwarded);
      final totalPossible = questions.fold(0, (sum, q) => sum + q.marks);

      return EvaluationResult(
        score: totalScore,
        totalMarks: totalPossible,
        overallFeedback: decoded['overallFeedback'] ?? 'Grading complete.',
        questionFeedbacks: feedbacks,
      );
    } catch (e) {
      debugPrint('❌ Evaluation Error: $e');
      throw Exception('OpenAI failed to evaluate: $e');
    }
  }
}
