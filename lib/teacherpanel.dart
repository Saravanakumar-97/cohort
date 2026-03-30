import 'dart:html' as html;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'teacher_profile.dart';
import 'gemini_service.dart';
import 'pdf_helper.dart';
import 'models.dart';

class TeacherPanel extends StatefulWidget {
  final String username;
  const TeacherPanel({super.key, required this.username});

  @override
  State<TeacherPanel> createState() => _TeacherPanelState();
}

class _TeacherPanelState extends State<TeacherPanel>
    with TickerProviderStateMixin {
  // Controllers
  final _notesTitleCtrl   = TextEditingController();
  final _notesSubjectCtrl = TextEditingController();
  final _testTitleCtrl    = TextEditingController();
  final _subjectCtrl      = TextEditingController();
  final _durationCtrl     = TextEditingController();
  final _oneMarkCtrl      = TextEditingController();
  final _twoMarkCtrl      = TextEditingController();
  final _fiveMarkCtrl     = TextEditingController();

  bool _isPublishing = false;
  bool _isUploading  = false;

  // File picker state
  html.File? _selectedFile;
  String?    _selectedFileName;
  int?       _selectedFileSize;
  Uint8List? _selectedFileBytes;

  bool _isAnalyzing = false;

  // Animations
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnim  = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut));
    _fadeCtrl.forward();

    // Listen to changes for dynamic total marks calculation
    _oneMarkCtrl.addListener(_updateTotalMarks);
    _twoMarkCtrl.addListener(_updateTotalMarks);
    _fiveMarkCtrl.addListener(_updateTotalMarks);
  }

  int _totalMarks = 0;
  void _updateTotalMarks() {
    setState(() {
      _totalMarks = (int.tryParse(_oneMarkCtrl.text) ?? 0) * 1 +
                    (int.tryParse(_twoMarkCtrl.text) ?? 0) * 2 +
                    (int.tryParse(_fiveMarkCtrl.text) ?? 0) * 5;
    });
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _notesTitleCtrl.dispose();  _notesSubjectCtrl.dispose();
    _testTitleCtrl.dispose();   _subjectCtrl.dispose();
    _durationCtrl.dispose();    
    _oneMarkCtrl.dispose();     _twoMarkCtrl.dispose();
    _fiveMarkCtrl.dispose();
    super.dispose();
  }

  // ── Helpers ────────────────────────────────────────────────────────────

  void _showToast(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.outfit(color: Colors.white)),
      backgroundColor: isError ? Colors.redAccent : const Color(0xFF00695C),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  String get _greeting {
    final h = TimeOfDay.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String get _displayName => widget.username.split('@')[0];

  String _formatBytes(int bytes) {
    if (bytes < 1024)       return '$bytes B';
    if (bytes < 1048576)    return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  }

  // ── Tab Methods ────────────────────────────────────────────────────────

  Widget _buildTab(int index, String label, IconData icon) {
    bool active = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? Colors.white.withOpacity(0.2) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(height: 2),
            Text(label, style: GoogleFonts.outfit(color: Colors.white, fontSize: 10, fontWeight: active ? FontWeight.bold : FontWeight.normal)),
          ]),
        ),
      ),
    );
  }

  // ── Dashboard Tab Content ──────────────────────────────────────────────

  Widget _dashboardTab() => Column(
    key: const ValueKey('dashboard'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _quickStatsStreams(),
      const SizedBox(height: 24),
      _sectionLabel('Live Assessments'),
      const SizedBox(height: 12),
      _liveAssessmentsList(),
    ],
  );

  Widget _quickStatsStreams() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('assessments')
          .where('status', isEqualTo: 'active')
          .snapshots(),
      builder: (context, snap) {
        final liveCount = snap.data?.docs.length ?? 0;
        return Row(children: [
          _quickStat('40', 'Students', Icons.people_alt_outlined, const Color(0xFF1A237E)),
          const SizedBox(width: 12),
          _quickStat('$liveCount', 'Live Tests', Icons.live_tv_rounded, const Color(0xFFC62828)),
          const SizedBox(width: 12),
          _quickStat('Avg Score', 'Analytics Tab', Icons.bar_chart_rounded, const Color(0xFFE65100)),
        ]);
      },
    );
  }

  Widget _liveAssessmentsList() => StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance.collection('assessments').where('status', isEqualTo: 'active').snapshots(),
    builder: (context, snap) {
      final docs = snap.data?.docs ?? [];
      if (docs.isEmpty) return _emptyState('No live assessments.');
      return Column(
        children: docs.map((doc) {
          final d = doc.data() as Map<String, dynamic>;
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration(),
            child: Row(children: [
              const Icon(Icons.quiz_rounded, color: Color(0xFFC62828)),
              const SizedBox(width: 14),
              Expanded(child: Text(d['title'] ?? '', style: GoogleFonts.outfit(fontWeight: FontWeight.w600))),
              IconButton(
                onPressed: () => _endAssessment(doc.id, d['title']),
                icon: const Icon(Icons.stop_circle_outlined, color: Colors.redAccent),
              ),
            ]),
          );
        }).toList(),
      );
    },
  );

  // ── Materials Tab Content ──────────────────────────────────────────────

  Widget _materialsTab() => Column(
    key: const ValueKey('materials'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionLabel('Upload Study Material'),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: _cardDecoration(),
        child: Column(children: [
          _styledField(_notesTitleCtrl, 'Notes Title', Icons.title_rounded, 'e.g. Linear Algebra'),
          const SizedBox(height: 14),
          _styledField(_notesSubjectCtrl, 'Subject', Icons.subject_outlined, 'e.g. Mathematics'),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: _pickFile,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F6FA),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: _selectedFileName == null 
                ? Column(children: [
                    Icon(Icons.cloud_upload_outlined, color: Colors.grey.shade400, size: 30),
                    const SizedBox(height: 8),
                    Text('Tap to select PDF/File', style: GoogleFonts.outfit(color: Colors.grey.shade600)),
                  ])
                : Column(children: [
                    const Icon(Icons.insert_drive_file_rounded, color: Color(0xFF1A1F36), size: 30),
                    const SizedBox(height: 8),
                    Text(_selectedFileName!, style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 13)),
                    const SizedBox(height: 8),
                    if (_isAnalyzing)
                      const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    else
                      TextButton.icon(
                        onPressed: _generateQuizFromFile,
                        icon: const Icon(Icons.auto_awesome, size: 16, color: Color(0xFFE65100)),
                        label: Text('✨ Generate Quiz from File', style: GoogleFonts.outfit(color: const Color(0xFFE65100), fontSize: 12, fontWeight: FontWeight.bold)),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      ),
                  ]),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _isUploading ? null : _uploadNotes,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1A237E), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: _isUploading ? const CircularProgressIndicator(color: Colors.white) : const Text('Upload Notes'),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 24),
      _sectionLabel('Recent Uploads'),
      const SizedBox(height: 12),
      _recentNotesList(),
    ],
  );

  Widget _recentNotesList() => StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance.collection('notes').orderBy('uploadedAt', descending: true).limit(5).snapshots(),
    builder: (context, snap) {
      final docs = snap.data?.docs ?? [];
      if (docs.isEmpty) return _emptyState('No materials uploaded yet.');
      return Column(
        children: docs.map((doc) {
          final d = doc.data() as Map<String, dynamic>;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: _cardDecoration(),
            child: Row(children: [
              const Icon(Icons.description_outlined, color: Colors.blueAccent),
              const SizedBox(width: 14),
              Expanded(child: Text(d['title'] ?? '', style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600))),
              Text(d['subject'] ?? '', style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey)),
            ]),
          );
        }).toList(),
      );
    },
  );

  // ── File Logic ──────────────────────────────────────────────

  void _pickFile() {
    final input = html.FileUploadInputElement()..accept = '.pdf,.txt'..multiple = false;
    input.click();
    input.onChange.listen((event) {
      final files = input.files;
      if (files != null && files.isNotEmpty) {
        final file = files.first;
        final reader = html.FileReader();
        reader.readAsArrayBuffer(file);
        reader.onLoadEnd.listen((e) {
          setState(() {
            _selectedFile     = file;
            _selectedFileName = file.name;
            _selectedFileSize = file.size;
            _selectedFileBytes = reader.result as Uint8List?;
          });
          _showToast('File selected: ${file.name}');
        });
      }
    });
  }

  Future<void> _generateQuizFromFile() async {
    if (_selectedFileBytes == null) {
      _showToast('Please select a PDF file first!', isError: true);
      return;
    }

    setState(() => _isAnalyzing = true);
    _showToast('🔍 Analyzing file content...');

    try {
      // 1. Extract text from PDF
      final String extractedText = await PDFHelper.extractText(_selectedFileBytes!);
      
      if (extractedText.length < 50) {
        throw 'The file seems to have too little text to generate a quiz.';
      }

      // 2. Call Gemini to generate questions
      _showToast('✨ AI is generating questions from content...');
      final questions = await GeminiService().generateQuestionsFromText(
        extractedText,
        oneMarkCount: int.tryParse(_oneMarkCtrl.text) ?? 0,
        twoMarkCount: int.tryParse(_twoMarkCtrl.text) ?? 0,
        fiveMarkCount: int.tryParse(_fiveMarkCtrl.text) ?? 0,
      );

      // 3. Auto-fill fields based on first question or context
      if (questions.isNotEmpty) {
        setState(() {
          _testTitleCtrl.text = "Quiz: ${_selectedFileName?.split('.').first ?? 'Unit Test'}";
          _subjectCtrl.text = _notesSubjectCtrl.text.isNotEmpty ? _notesSubjectCtrl.text : "Extracted Subject";
          _selectedTab = 2; // Switch to Test tab to review
        });
        
        // Temporarily store generated questions to publish later
        _tempGeneratedQuestions = questions;
        _showToast('✅ Questions generated! Review and Publish.');
      }
    } catch (e) {
      _showToast('$e', isError: true);
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  List<AssessmentQuestion>? _tempGeneratedQuestions;

  Future<void> _uploadNotes() async {
    final title = _notesTitleCtrl.text.trim();
    final subject = _notesSubjectCtrl.text.trim();
    if (title.isEmpty || subject.isEmpty || _selectedFile == null) {
      _showToast('Fill all fields and select a file', isError: true);
      return;
    }
    setState(() => _isUploading = true);
    try {
      await FirebaseFirestore.instance.collection('notes').add({
        'title': title,
        'subject': subject,
        'fileName': _selectedFileName,
        'fileSize': _selectedFileSize,
        'uploadedAt': FieldValue.serverTimestamp(),
        'uploaderEmail': widget.username,
      });
      _notesTitleCtrl.clear(); _notesSubjectCtrl.clear();
      setState(() { _selectedFileName = null; _isUploading = false; });
      _showToast('Notes uploaded successfully!');
    } catch (e) {
      setState(() => _isUploading = false);
      _showToast('Upload failed: $e', isError: true);
    }
  }

  // ── Test Tab Content ───────────────────────────────────────────────────

  Widget _testTab() => Column(
    key: const ValueKey('test'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionLabel('Create Assessment'),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(24),
        decoration: _cardDecoration().copyWith(
          border: Border.all(color: const Color(0xFF1A237E).withOpacity(0.1), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, 
          children: [
            // ── Title & AI Suggest ──
            Row(children: [
              Expanded(child: _styledField(_testTitleCtrl, 'Assessment Title *', Icons.title_rounded, 'e.g. Mid Term')),
              const SizedBox(width: 12),
              Column(
                children: [
                  IconButton.filled(
                    onPressed: _aiSuggestTemplate,
                    icon: const Icon(Icons.auto_awesome, size: 20),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF1A1F36), 
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(12),
                    ),
                    tooltip: 'AI Suggest Structure',
                  ),
                  Text('Magic', style: GoogleFonts.outfit(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold)),
                ],
              ),
            ]),
            const SizedBox(height: 18),

            // ── Subject & Duration ──
            Row(children: [
              Expanded(child: _styledField(_subjectCtrl, 'Subject *', Icons.subject_outlined, 'e.g. Physics')),
              const SizedBox(width: 14),
              Expanded(child: _styledField(_durationCtrl, 'Duration (Mins)', Icons.timer_outlined, '45', inputType: TextInputType.number)),
            ]),
            const SizedBox(height: 24),

            // ── Question Configuration Section ──
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FE),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.indigo.shade50),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _sectionLabel('Question Configuration'),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A237E),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Total Marks: $_totalMarks',
                          style: GoogleFonts.outfit(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: _styledField(_oneMarkCtrl, '1 Mark', Icons.filter_1_rounded, '0', inputType: TextInputType.number)),
                    const SizedBox(width: 10),
                    Expanded(child: _styledField(_twoMarkCtrl, '2 Mark', Icons.filter_2_rounded, '0', inputType: TextInputType.number)),
                    const SizedBox(width: 10),
                    Expanded(child: _styledField(_fiveMarkCtrl, '5 Mark', Icons.filter_5_rounded, '0', inputType: TextInputType.number)),
                  ]),
                ],
              ),
            ),
            
            const SizedBox(height: 24),

            // ── Action Button ──
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _isPublishing ? null : _publishAssessment,
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text(
                  _isPublishing ? 'AI Generating & Publishing...' : 'Publish Assessment Now',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32), 
                  foregroundColor: Colors.white, 
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      _sectionLabel('Archive Assessments'),
      const SizedBox(height: 12),
      _publishedTestsList(),
    ],
  );

  Future<void> _aiSuggestTemplate() async {
    if (_testTitleCtrl.text.isEmpty && _subjectCtrl.text.isEmpty) {
      _showToast('Enter a topic first!', isError: true);
      return;
    }
    _showToast('✨ AI is suggesting a structure...');
    try {
      final res = await GeminiService().suggestAssessmentTemplate(
          _testTitleCtrl.text.isNotEmpty ? _testTitleCtrl.text : 'New Topic', 
          _subjectCtrl.text.isNotEmpty ? _subjectCtrl.text : 'General');
      setState(() {
        _testTitleCtrl.text = res['title'] ?? _testTitleCtrl.text;
        _oneMarkCtrl.text  = (res['oneMark'] ?? 5).toString();
        _twoMarkCtrl.text  = (res['twoMark'] ?? 3).toString();
        _fiveMarkCtrl.text = (res['fiveMark'] ?? 2).toString();
        _durationCtrl.text = (res['duration'] ?? 45).toString();
      });
      _showToast('🪄 AI Wizards complete. Review details.');
    } catch (e) {
      _showToast('OpenAI Error: $e', isError: true);
    }
  }

  Future<void> _publishAssessment() async {
    final title = _testTitleCtrl.text.trim();
    final subject = _subjectCtrl.text.trim();
    if (title.isEmpty || subject.isEmpty) {
      _showToast('Title and subject required', isError: true);
      return;
    }
    setState(() => _isPublishing = true);
    try {
      List<AssessmentQuestion> questions;
      
      // Use existing pre-generated questions if available from file analysis
      if (_tempGeneratedQuestions != null) {
        questions = _tempGeneratedQuestions!;
        _tempGeneratedQuestions = null;
      } else {
        _showToast('💎 AI generating questions...');
        questions = await GeminiService().generateQuestions(
          topic: title,
          subject: subject,
          oneMarkCount: int.tryParse(_oneMarkCtrl.text) ?? 0,
          twoMarkCount: int.tryParse(_twoMarkCtrl.text) ?? 0,
          fiveMarkCount: int.tryParse(_fiveMarkCtrl.text) ?? 0,
        );
      }

      await FirebaseFirestore.instance.collection('assessments').add({
        'title': title,
        'subject': subject,
        'duration': int.tryParse(_durationCtrl.text) ?? 45,
        'oneMarkQuestions': int.tryParse(_oneMarkCtrl.text) ?? 0,
        'twoMarkQuestions': int.tryParse(_twoMarkCtrl.text) ?? 0,
        'fiveMarkQuestions': int.tryParse(_fiveMarkCtrl.text) ?? 0,
        'questions': questions.map((q) => q.toJson()).toList(),
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
        'createdByEmail': widget.username,
      });
      _testTitleCtrl.clear(); _subjectCtrl.clear();
      _oneMarkCtrl.clear(); _twoMarkCtrl.clear(); _fiveMarkCtrl.clear();
      setState(() { _isPublishing = false; _selectedTab = 0; });
      _showToast('Assessment Published with AI Questions!');
    } catch (e) {
      setState(() => _isPublishing = false);
      _showToast('Publish failed: $e', isError: true);
    }
  }

  Widget _publishedTestsList() => StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance.collection('assessments').orderBy('createdAt', descending: true).snapshots(),
    builder: (context, snap) {
      final docs = snap.data?.docs ?? [];
      if (docs.isEmpty) return _emptyState('No tests found.');
      return Column(
        children: docs.map((doc) {
          final d = doc.data() as Map<String, dynamic>;
          final isActive = d['status'] == 'active';
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: _cardDecoration(),
            child: Row(children: [
              Icon(Icons.quiz_outlined, color: isActive ? Colors.redAccent : Colors.grey),
              const SizedBox(width: 14),
              Expanded(child: Text(d['title'] ?? '', style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600))),
              if (isActive) IconButton(onPressed: () => _endAssessment(doc.id, d['title']), icon: const Icon(Icons.delete_sweep_rounded, color: Colors.redAccent)),
            ]),
          );
        }).toList(),
      );
    },
  );

  Future<void> _endAssessment(String docId, String title) async {
    await FirebaseFirestore.instance.collection('assessments').doc(docId).update({'status': 'archived'});
    _showToast('Assessment "$title" archived.');
  }

  // ── Analytics Tab Content ──────────────────────────────────────────────

  Widget _analyticsTab() => Column(
    key: const ValueKey('analytics'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionLabel('Student Submissions'),
      const SizedBox(height: 12),
      StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('submissions').orderBy('submittedAt', descending: true).snapshots(),
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) return _emptyState('No submissions yet.');
          return Column(
            children: docs.map((doc) {
              final d = doc.data() as Map<String, dynamic>;
              final p = (d['percentage'] as num?)?.toDouble() ?? 0;
              final color = p >= 75 ? const Color(0xFF00897B) : const Color(0xFF3949AB);
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: _cardDecoration(),
                child: Row(children: [
                  CircleAvatar(backgroundColor: color.withOpacity(0.1), child: Text(d['studentName']?[0].toUpperCase() ?? 'S', style: TextStyle(color: color))),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(d['studentName'] ?? 'Student', style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                      Text(d['assessmentTitle'] ?? 'Test', style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey)),
                    ]),
                  ),
                  Text('${d['score']} / ${d['totalMarks']}', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: color)),
                ]),
              );
            }).toList(),
          );
        },
      ),
    ],
  );

  // ── Shared UI ──────────────────────────────────────────────────────────

  Widget _emptyState(String msg) => Container(
    padding: const EdgeInsets.all(40),
    width: double.infinity,
    decoration: _cardDecoration(),
    child: Column(children: [
      Icon(Icons.inbox_outlined, color: Colors.grey.shade300, size: 40),
      const SizedBox(height: 12),
      Text(msg, style: GoogleFonts.outfit(color: Colors.grey.shade400)),
    ]),
  );

  Widget _sectionLabel(String title) => Text(title,
      style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.w700,
          color: const Color(0xFF1A1F36)));

  Widget _quickStat(String value, String label, IconData icon, Color color) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: color.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Column(children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(value, style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            Text(label, style: GoogleFonts.outfit(fontSize: 10, color: Colors.grey.shade400)),
          ]),
        ),
      );

  Widget _styledField(TextEditingController ctrl, String label, IconData icon, String hint, {TextInputType inputType = TextInputType.text}) =>
      TextField(
        controller: ctrl,
        keyboardType: inputType,
        style: GoogleFonts.outfit(fontSize: 14),
        decoration: InputDecoration(
          labelText: label, hintText: hint,
          prefixIcon: Icon(icon, size: 18, color: const Color(0xFF1A237E)),
          filled: true, fillColor: const Color(0xFFF5F6FA),
          contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF1A237E), width: 1.5)),
        ),
      );

  BoxDecoration _cardDecoration() => BoxDecoration(
      color: Colors.white, borderRadius: BorderRadius.circular(18),
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 12, offset: const Offset(0, 4))]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 200, pinned: true,
                backgroundColor: const Color(0xFF1A237E),
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0xFF1A237E), Color(0xFF3949AB)]),
                    ),
                    padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
                    child: StreamBuilder<DocumentSnapshot>(
                      stream: FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid).snapshots(),
                      builder: (context, snap) {
                        final data = snap.data?.data() as Map<String, dynamic>?;
                        final name = data?['name'] ?? _displayName;
                        final dept = data?['department'] ?? 'AI & ML Department';
                        
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_greeting + ', Prof.', 
                                style: GoogleFonts.outfit(color: Colors.white70, fontSize: 11)),
                            const SizedBox(height: 2),
                            Row(children: [
                              Expanded(
                                child: Text(name, 
                                    style: GoogleFonts.outfit(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                              ),
                              IconButton(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TeacherProfilePage(username: widget.username))),
                                icon: const Icon(Icons.account_circle_outlined, color: Colors.white),
                                padding: EdgeInsets.zero,
                                tooltip: 'Profile',
                              ),
                            ]),
                            Text(dept, 
                                style: GoogleFonts.outfit(color: Colors.white70, fontSize: 10)),
                          ],
                        );
                      }
                    ),
                  ),
                ),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(60),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(children: [
                      _buildTab(0, 'Home', Icons.home_rounded),
                      _buildTab(1, 'Study', Icons.library_books_rounded),
                      _buildTab(2, 'Test', Icons.quiz_rounded),
                      _buildTab(3, 'Stats', Icons.analytics_rounded),
                    ]),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _selectedTab == 0 ? _dashboardTab() : _selectedTab == 1 ? _materialsTab() : _selectedTab == 2 ? _testTab() : _analyticsTab(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
