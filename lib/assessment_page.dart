import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'gemini_service.dart';
import 'models.dart';
import 'results_page.dart';

class AssessmentPage extends StatefulWidget {
  final String assessmentId;
  final Map<String, dynamic> assessmentData;
  final String studentName;

  const AssessmentPage({
    super.key,
    required this.assessmentId,
    required this.assessmentData,
    required this.studentName,
  });

  @override
  State<AssessmentPage> createState() => _AssessmentPageState();
}

class _AssessmentPageState extends State<AssessmentPage> {
  // ── State ──────────────────────────────────────────────────────────────
  List<AssessmentQuestion> _questions = [];
  List<String?> _answers = [];
  bool _loading     = true;
  bool _submitting  = false;
  String _loadingMsg = 'AI is generating your questions...';
  String? _error;

  // Timer
  late int _secondsLeft;
  Timer? _timer;
  int _currentQuestion = 0;

  final _gemini = GeminiService();

  @override
  void initState() {
    super.initState();
    final duration = (widget.assessmentData['duration'] as num?)?.toInt() ?? 30;
    _secondsLeft = duration * 60;
    
    // 🚀 RELIABILITY BOOST: Load from DB if pre-generated
    if (widget.assessmentData['questions'] != null) {
      _loadPreGeneratedQuestions();
    } else {
      _generateQuestionsFallback();
    }
  }

  void _loadPreGeneratedQuestions() {
    try {
      final List<dynamic> qList = widget.assessmentData['questions'];
      setState(() {
        _questions = qList.map((e) => AssessmentQuestion.fromJson(e)).toList();
        _answers = List.filled(_questions.length, null);
        _loading = false;
      });
      _startTimer();
    } catch (e) {
      setState(() { _loading = false; _error = "Format Error: $e"; });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ── Question Generation (Legacy Fallback) ───────────────────────────────
  Future<void> _generateQuestionsFallback() async {
    try {
      final d = widget.assessmentData;
      final questions = await _gemini.generateQuestions(
        topic         : d['title'] ?? 'General Knowledge',
        subject       : d['subject'] ?? 'General',
        oneMarkCount  : (d['oneMarkQuestions'] as num?)?.toInt() ?? 3,
        twoMarkCount  : (d['twoMarkQuestions'] as num?)?.toInt() ?? 2,
        fiveMarkCount : (d['fiveMarkQuestions'] as num?)?.toInt() ?? 1,
      );
      setState(() {
        _questions  = questions;
        _answers    = List.filled(questions.length, null);
        _loading    = false;
      });
      _startTimer();
    } catch (e) {
      setState(() {
        _loading = false;
        _error   = e.toString();
      });
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 0) {
        t.cancel();
        _submitAnswers(autoSubmit: true);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  String get _timerText {
    final m = _secondsLeft ~/ 60;
    final s = _secondsLeft % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Color get _timerColor {
    if (_secondsLeft < 60)  return Colors.red;
    if (_secondsLeft < 300) return Colors.orange;
    return Colors.green;
  }

  // ── Submit ─────────────────────────────────────────────────────────────
  Future<void> _submitAnswers({bool autoSubmit = false}) async {
    if (!autoSubmit) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18)),
          title: Text('Submit Assessment?',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
          content: Text(
            'You have answered '
            '${_answers.where((a) => a != null && a.isNotEmpty).length}'
            ' of ${_questions.length} questions.',
            style: GoogleFonts.outfit(color: Colors.grey.shade600)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('Cancel',
                  style: GoogleFonts.outfit(color: Colors.grey))),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3949AB),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
              child: Text('Submit',
                  style: GoogleFonts.outfit(color: Colors.white,
                      fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    _timer?.cancel();
    setState(() => _submitting = true);

    try {
      // AI evaluates answers using Gemini
      final result = await _gemini.evaluateAnswers(
        questions: _questions,
        answers  : _answers,
      );

      // Save result to Firestore
      final uid = FirebaseAuth.instance.currentUser?.uid;
      await FirebaseFirestore.instance.collection('submissions').add({
        'assessmentId'  : widget.assessmentId,
        'assessmentTitle': widget.assessmentData['title'],
        'studentUid'    : uid ?? '',
        'studentName'   : widget.studentName,
        'score'         : result.score,
        'totalMarks'    : result.totalMarks,
        'percentage'    : result.percentage,
        'grade'         : result.grade,
        'submittedAt'   : FieldValue.serverTimestamp(),
      });

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ResultsPage(
              result      : result,
              questions   : _questions,
              answers     : _answers,
              assessmentTitle: widget.assessmentData['title'] ?? 'Assessment',
              studentName : widget.studentName,
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _submitting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Evaluation failed: $e',
              style: GoogleFonts.outfit(color: Colors.white)),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ));
      }
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (_submitting) return _evaluatingScreen();
    if (_loading)    return _loadingScreen();
    if (_error != null) return _errorScreen();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: Column(
        children: [
          // ── Top Bar ─────────────────────────────────────────────
          _topBar(),

          // ── Question Navigator ───────────────────────────────────
          _questionNavigator(),

          // ── Question Content ─────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: _questionCard(),
            ),
          ),

          // ── Bottom Nav ───────────────────────────────────────────
          _bottomNav(),
        ],
      ),
    );
  }

  // ── Screens ────────────────────────────────────────────────────────────

  Widget _loadingScreen() => Scaffold(
        backgroundColor: const Color(0xFF1A237E),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 3),
              ),
              const SizedBox(height: 28),
              Text('✨ AI is generating questions...',
                  style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text('Powered by Google Gemini',
                  style: GoogleFonts.outfit(
                      color: Colors.white54, fontSize: 13)),
            ],
          ),
        ),
      );

  Widget _evaluatingScreen() => Scaffold(
        backgroundColor: const Color(0xFF1A237E),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 3),
              ),
              const SizedBox(height: 28),
              Text('🤖 AI is evaluating your answers...',
                  style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text('Analyzing each response carefully',
                  style: GoogleFonts.outfit(
                      color: Colors.white54, fontSize: 13)),
            ],
          ),
        ),
      );

  Widget _errorScreen() => Scaffold(
        backgroundColor: const Color(0xFFF5F6FA),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1A237E),
          foregroundColor: Colors.white,
          title: Text('Error', style: GoogleFonts.outfit()),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: Colors.redAccent, size: 64),
                const SizedBox(height: 20),
                Text('Could not load questions',
                    style: GoogleFonts.outfit(
                        fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      _error ?? '',
                      style: GoogleFonts.outfit(
                          color: Colors.red.shade700, fontSize: 13),
                      textAlign: TextAlign.left,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_error != null && _error!.contains('Technical Log'))
                  Text(
                    'The system tried multiple models but all failed. Review the technical log above to see if it\'s a quota, region, or API key issue.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey.shade600),
                  ),
                const SizedBox(height: 24),
                if (_error!.contains('API key'))
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.shade300),
                    ),
                    child: Text(
                      '1. Visit https://aistudio.google.com/app/apikey\n'
                      '2. Create a free API key\n'
                      '3. Paste it in lib/gemini_service.dart',
                      style: GoogleFonts.outfit(
                          fontSize: 13, color: Colors.amber.shade900),
                    ),
                  ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _error = null;
                      _loading = true;
                    });
                    _generateQuestionsFallback();
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text('Retry System', style: GoogleFonts.outfit()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1A237E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back),
                  label: Text('Go Back', style: GoogleFonts.outfit()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF1A237E),
                    side: const BorderSide(color: Color(0xFF1A237E)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  // ── Components ─────────────────────────────────────────────────────────

  Widget _topBar() => Container(
        padding: EdgeInsets.fromLTRB(
            20, MediaQuery.of(context).padding.top + 12, 20, 12),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1A237E), Color(0xFF3949AB)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Text(widget.assessmentData['title'] ?? 'Assessment',
                  style: GoogleFonts.outfit(
                      color: Colors.white, fontSize: 16,
                      fontWeight: FontWeight.w700)),
              Text(
                '${widget.assessmentData['subject'] ?? ''}  ·  '
                '${_questions.length} Questions  ·  '
                '${widget.assessmentData['totalMarks'] ?? 0} Marks',
                style: GoogleFonts.outfit(
                    color: Colors.white70, fontSize: 12)),
            ]),
          ),
          // Timer
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: _timerColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _timerColor.withOpacity(0.5)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.timer_outlined, color: _timerColor, size: 16),
              const SizedBox(width: 6),
              Text(_timerText,
                  style: GoogleFonts.outfit(
                      color: _timerColor,
                      fontWeight: FontWeight.bold, fontSize: 16)),
            ]),
          ),
        ]),
      );

  Widget _questionNavigator() => Container(
        height: 52,
        color: Colors.white,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          itemCount: _questions.length,
          itemBuilder: (_, i) {
            final isCurrent  = i == _currentQuestion;
            final isAnswered = _answers[i] != null && _answers[i]!.isNotEmpty;
            Color bg;
            if (isCurrent)   bg = const Color(0xFF3949AB);
            else if (isAnswered) bg = const Color(0xFF00695C);
            else             bg = Colors.grey.shade200;

            return GestureDetector(
              onTap: () => setState(() => _currentQuestion = i),
              child: Container(
                width: 36, height: 36,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                    color: bg, borderRadius: BorderRadius.circular(8)),
                child: Center(
                  child: Text('${i + 1}',
                      style: GoogleFonts.outfit(
                          color: isCurrent || isAnswered
                              ? Colors.white
                              : Colors.grey.shade600,
                          fontWeight: FontWeight.w600,
                          fontSize: 13)),
                ),
              ),
            );
          },
        ),
      );

  Widget _questionCard() {
    final q = _questions[_currentQuestion];
    final qNum = _currentQuestion + 1;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Question header
      Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _typeColor(q.type).withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '${_typeLabel(q.type)}  ·  ${q.marks} Mark${q.marks > 1 ? 's' : ''}',
            style: GoogleFonts.outfit(
                fontSize: 11, fontWeight: FontWeight.w600,
                color: _typeColor(q.type))),
        ),
        const Spacer(),
        Text('Q$qNum / ${_questions.length}',
            style: GoogleFonts.outfit(
                fontSize: 12, color: Colors.grey.shade400)),
      ]),
      const SizedBox(height: 16),

      // Question text
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Text(q.question,
            style: GoogleFonts.outfit(
                fontSize: 16, fontWeight: FontWeight.w600,
                color: const Color(0xFF1A1F36), height: 1.5)),
      ),

      const SizedBox(height: 20),

      // Answer area
      if (q.type == 'mcq') _mcqOptions(q) else _textAnswer(q),

      const SizedBox(height: 20),
    ]);
  }

  Widget _mcqOptions(AssessmentQuestion q) => Column(
        children: List.generate(q.options.length, (i) {
          final selected = _answers[_currentQuestion] == '$i';
          final label    = String.fromCharCode(65 + i); // A B C D
          return GestureDetector(
            onTap: () => setState(() => _answers[_currentQuestion] = '$i'),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFF3949AB)
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected
                      ? const Color(0xFF3949AB)
                      : Colors.grey.shade200,
                  width: selected ? 2 : 1,
                ),
                boxShadow: selected
                    ? [BoxShadow(
                        color: const Color(0xFF3949AB).withOpacity(0.2),
                        blurRadius: 12, offset: const Offset(0, 4))]
                    : [BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 8, offset: const Offset(0, 2))],
              ),
              child: Row(children: [
                Container(
                  width: 30, height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? Colors.white.withOpacity(0.2)
                        : Colors.grey.shade100,
                  ),
                  child: Center(
                    child: Text(label,
                        style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            color: selected
                                ? Colors.white
                                : Colors.grey.shade600,
                            fontSize: 13)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(q.options[i],
                      style: GoogleFonts.outfit(
                          color: selected ? Colors.white : const Color(0xFF1A1F36),
                          fontSize: 14,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400)),
                ),
                if (selected)
                  const Icon(Icons.check_circle,
                      color: Colors.white, size: 20),
              ]),
            ),
          );
        }),
      );

  Widget _textAnswer(AssessmentQuestion q) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: TextField(
          maxLines: q.type == 'long' ? 8 : 4,
          onChanged: (v) => _answers[_currentQuestion] = v,
          controller: TextEditingController(
              text: _answers[_currentQuestion] ?? '')
            ..selection = TextSelection.collapsed(
                offset: _answers[_currentQuestion]?.length ?? 0),
          style: GoogleFonts.outfit(fontSize: 14, height: 1.6),
          decoration: InputDecoration(
            hintText: q.type == 'long'
                ? 'Write a detailed answer...'
                : 'Write your answer here...',
            hintStyle: GoogleFonts.outfit(
                color: Colors.grey.shade400, fontSize: 14),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.all(18),
          ),
        ),
      );

  Widget _bottomNav() => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        color: Colors.white,
        child: Row(children: [
          if (_currentQuestion > 0)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    setState(() => _currentQuestion--),
                icon: const Icon(Icons.arrow_back_ios_rounded, size: 14),
                label: Text('Previous',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF3949AB),
                  side: const BorderSide(color: Color(0xFF3949AB)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          if (_currentQuestion > 0) const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: _currentQuestion < _questions.length - 1
                ? ElevatedButton.icon(
                    onPressed: () =>
                        setState(() => _currentQuestion++),
                    icon: Text('Next',
                        style: GoogleFonts.outfit(
                            fontWeight: FontWeight.w600, fontSize: 15)),
                    label: const Icon(
                        Icons.arrow_forward_ios_rounded, size: 14),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF3949AB),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  )
                : ElevatedButton.icon(
                    onPressed: () => _submitAnswers(),
                    icon: const Icon(Icons.check_circle_rounded, size: 18),
                    label: Text('Submit & Evaluate',
                        style: GoogleFonts.outfit(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00695C),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
          ),
        ]),
      );

  Color _typeColor(String type) {
    switch (type) {
      case 'mcq':   return const Color(0xFF3949AB);
      case 'short': return const Color(0xFF00695C);
      default:      return const Color(0xFFE65100);
    }
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'mcq':   return 'MCQ';
      case 'short': return 'Short Answer';
      default:      return 'Long Answer';
    }
  }
}
