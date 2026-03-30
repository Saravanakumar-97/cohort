import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'student_profile.dart';
import 'assessment_page.dart';

class StudentDashboard extends StatefulWidget {
  final String username;
  const StudentDashboard({super.key, required this.username});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard>
    with TickerProviderStateMixin {
  final _feedbackCtrl = TextEditingController();
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut));
    _fadeCtrl.forward();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _feedbackCtrl.dispose();
    super.dispose();
  }

  String get _greeting {
    final h = TimeOfDay.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String get _displayName => widget.username.split('@')[0];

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
              // ── Collapsible Hero Header ──────────────────────────
              SliverAppBar(
                expandedHeight: 200,
                pinned: true,
                backgroundColor: const Color(0xFF3949AB),
                foregroundColor: Colors.white,
                elevation: 0,
                actions: [
                  GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => StudentProfilePage(
                            username: widget.username))),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.white.withOpacity(0.25),
                        child: Text(
                          _displayName[0].toUpperCase(),
                          style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16),
                        ),
                      ),
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.pin,
                  background: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF283593), Color(0xFF5C6BC0)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text('$_greeting,',
                            style: GoogleFonts.outfit(
                                color: Colors.white70, fontSize: 15)),
                        const SizedBox(height: 4),
                        Text(
                          _displayName,
                          style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5),
                        ),
                        const SizedBox(height: 8),
                        Text('AI & ML  ·  2nd Year  ·  Batch 2023–27',
                            style: GoogleFonts.outfit(
                                color: Colors.white.withOpacity(0.65),
                                fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Body ─────────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Quick Stats Row ──────────────────────────
                      _quickStatsStreams(),

                      const SizedBox(height: 28),

                      // ── Overall Performance ──────────────────────
                      _sectionLabel('Overall Performance'),
                      const SizedBox(height: 12),
                      _overallPerformanceStreams(),

                      const SizedBox(height: 24),

                      // ── Current Assessment ───────────────────────
                      _sectionLabel('Current Assessment'),
                      const SizedBox(height: 12),
                      _currentAssessmentCard(),

                      const SizedBox(height: 24),

                      // ── Study Materials ──────────────────────────
                      _sectionLabel('Study Materials'),
                      const SizedBox(height: 12),
                      _studyMaterialsSection(),

                      const SizedBox(height: 24),

                      // ── Recent Results ───────────────────────────
                      _sectionLabel('Recent Results'),
                      const SizedBox(height: 12),
                      _recentResultsStreams(),

                      const SizedBox(height: 24),

                      // ── Feedback ─────────────────────────────────
                      _sectionLabel('Submit Feedback'),
                      const SizedBox(height: 12),
                      _feedbackCard(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Data Streams & Calculations ────────────────────────────────────────

  Widget _quickStatsStreams() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('submissions')
          .where('studentUid', isEqualTo: uid)
          .snapshots(),
      builder: (context, subSnap) {
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('assessments')
              .where('status', isEqualTo: 'active')
              .snapshots(),
          builder: (context, assessSnap) {
            final subs = subSnap.data?.docs ?? [];
            final totalTests = subs.length;
            double avg = 0;
            if (totalTests > 0) {
              final totalPerc = subs.fold<double>(0, (s, d) => s + ((d.data() as Map)['percentage'] as num).toDouble());
              avg = totalPerc / totalTests;
            }

            final activeAssessments = assessSnap.data?.docs ?? [];
            final submittedIds = subs.map((s) => (s.data() as Map)['assessmentId']).toSet();
            final pendingCount = activeAssessments.where((a) => !submittedIds.contains(a.id)).length;

            return Row(children: [
              _quickStat('${avg.toInt()}%', 'Avg Score', Icons.trending_up_rounded, const Color(0xFF3949AB)),
              const SizedBox(width: 12),
              _quickStat('$totalTests', 'Tests Done', Icons.assignment_turned_in_outlined, const Color(0xFF00897B)),
              const SizedBox(width: 12),
              _quickStat('$pendingCount', 'Pending', Icons.pending_actions_rounded, const Color(0xFFE65100)),
            ]);
          },
        );
      },
    );
  }

  Widget _overallPerformanceStreams() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('submissions')
          .where('studentUid', isEqualTo: uid)
          .snapshots(),
      builder: (context, snap) {
        final subs = snap.data?.docs ?? [];
        double avg = 0;
        if (subs.isNotEmpty) {
          final totalPerc = subs.fold<double>(0, (s, d) => s + ((d.data() as Map)['percentage'] as num).toDouble());
          avg = totalPerc / subs.length;
        }

        // Filter by subject for the mini rows
        Map<String, List<double>> subjectScores = {};
        for(var doc in subs) {
          final d = doc.data() as Map;
          final sub = d['assessmentTitle']?.split('–')?.first?.trim() ?? 'General';
          final p = (d['percentage'] as num).toDouble() / 100;
          subjectScores.putIfAbsent(sub, () => []).add(p);
        }

        return _performanceCardUI(avg / 100, subjectScores);
      },
    );
  }

  Widget _studyMaterialsSection() => StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance.collection('notes').limit(5).snapshots(),
    builder: (context, snap) {
      final docs = snap.data?.docs ?? [];
      if (docs.isEmpty) {
        return _emptyState('No materials uploaded yet.');
      }
      return SizedBox(
        height: 110,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final d = docs[i].data() as Map<String, dynamic>;
            return _noteCard(d);
          },
        ),
      );
    },
  );

  Widget _recentResultsStreams() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('submissions')
          .where('studentUid', isEqualTo: uid)
          .orderBy('submittedAt', descending: true)
          .limit(3)
          .snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) return _emptyState('No result history.');
        return Column(
          children: docs.map((doc) {
            final d = doc.data() as Map<String, dynamic>;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _recentResultCard(
                d['assessmentTitle'] ?? 'Assessment',
                '${d['score']} / ${d['totalMarks']}',
                (d['percentage'] as num).toDouble() / 100,
                d['percentage'] >= 75 ? const Color(0xFF00897B) : const Color(0xFF3949AB),
                '${(d['grade'] ?? 'N/A')}',
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // ── Widget Builders ────────────────────────────────────────────────────

  Widget _emptyState(String msg) => Container(
    padding: const EdgeInsets.all(20),
    width: double.infinity,
    decoration: _cardDecoration(),
    child: Text(msg, textAlign: TextAlign.center, style: GoogleFonts.outfit(color: Colors.grey.shade400)),
  );

  Widget _noteCard(Map<String, dynamic> d) {
    final name = d['fileName'] ?? 'Note';
    final ext = name.split('.').last.toLowerCase();
    final isPdf = ext == 'pdf';
    return Container(
      width: 140,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(isPdf ? Icons.picture_as_pdf_outlined : Icons.description_outlined, 
             color: isPdf ? Colors.redAccent : const Color(0xFF3949AB), size: 24),
        const Spacer(),
        Text(d['title'] ?? 'Notes', 
             maxLines: 1, overflow: TextOverflow.ellipsis,
             style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600)),
        Text(d['subject'] ?? '', style: GoogleFonts.outfit(fontSize: 10, color: Colors.grey.shade400)),
      ]),
    );
  }

  Widget _performanceCardUI(double overall, Map<String, List<double>> subjects) => Container(
        padding: const EdgeInsets.all(22),
        decoration: _cardDecoration(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Circular progress
              SizedBox(
                width: 90,
                height: 90,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox(
                    width: 90, height: 90,
                    child: CircularProgressIndicator(
                      value: overall,
                      strokeWidth: 9,
                      backgroundColor: Colors.grey.shade100,
                      valueColor: const AlwaysStoppedAnimation(
                          Color(0xFF3949AB)),
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${(overall * 100).toInt()}%',
                        style: GoogleFonts.outfit(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF3949AB))),
                    Text('Score',
                        style: GoogleFonts.outfit(
                            fontSize: 10, color: Colors.grey.shade400)),
                  ]),
                ]),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: subjects.entries.map((e) {
                      final avg = e.value.reduce((a, b) => a + b) / e.value.length;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: _miniProgressRow(e.key, avg, const Color(0xFF3949AB)),
                      );
                    }).toList().take(3).toList(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFE8EAF6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              const Icon(Icons.auto_awesome, color: Color(0xFF3949AB), size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  overall > 0.7 
                      ? 'Great consistency in your learning journey!' 
                      : 'Take some assessments to build your profile.',
                  style: GoogleFonts.outfit(
                      fontSize: 12, color: const Color(0xFF3949AB)),
                ),
              ),
            ]),
          ),
        ]),
      );

  Widget _miniProgressRow(String subject, double value, Color color) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(subject,
              style: GoogleFonts.outfit(
                  fontSize: 12, color: Colors.grey.shade600)),
          Text('${(value * 100).toInt()}%',
              style: GoogleFonts.outfit(
                  fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 6,
            backgroundColor: Colors.grey.shade100,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ]);

  Widget _currentAssessmentCard() => StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('assessments')
            .where('status', isEqualTo: 'active')
            .snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: Color(0xFF3949AB)));
          }
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) {
            return Container(
              padding: const EdgeInsets.all(20),
              decoration: _cardDecoration(),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.hourglass_empty_rounded,
                      color: Colors.grey.shade400, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('No Active Assessment',
                        style: GoogleFonts.outfit(
                            fontSize: 14, fontWeight: FontWeight.w600,
                            color: Colors.grey.shade500)),
                    Text('Your teacher hasn\'t published a test yet.',
                        style: GoogleFonts.outfit(
                            fontSize: 12, color: Colors.grey.shade400)),
                  ]),
                ),
              ]),
            );
          }
          return Column(
            children: docs.map((doc) {
              final d = doc.data() as Map<String, dynamic>;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF283593), Color(0xFF3949AB)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [BoxShadow(
                        color: const Color(0xFF3949AB).withOpacity(0.3),
                        blurRadius: 16, offset: const Offset(0, 6))],
                  ),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.quiz_rounded,
                          color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Row(children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.redAccent,
                              borderRadius: BorderRadius.circular(20)),
                            child: Text('🔴 LIVE',
                                style: GoogleFonts.outfit(
                                    fontSize: 9, color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1)),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(d['title'] ?? 'Assessment',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                    color: Colors.white, fontSize: 14,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        Text(
                          '${d['subject'] ?? ''}  ·  '
                          '${d['totalMarks'] ?? 0} Marks  ·  '
                          '${d['duration'] ?? 45} min',
                          style: GoogleFonts.outfit(
                              color: Colors.white70, fontSize: 12)),
                      ]),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AssessmentPage(
                              assessmentId   : doc.id,
                              assessmentData : d,
                              studentName    : widget.username,
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF3949AB),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        elevation: 0),
                      child: Text('Start',
                          style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              );
            }).toList(),
          );
        },
      );

  Widget _recentResultCard(String title, String score, double percent,
      Color color, String time) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: Row(children: [
          Container(
            width: 46, height: 46,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                '${(percent * 100).toInt()}%',
                style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: color),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Text(title,
                  style: GoogleFonts.outfit(
                      fontSize: 14, fontWeight: FontWeight.w600,
                      color: const Color(0xFF1A1F36))),
              const SizedBox(height: 3),
              Row(children: [
                Text('Score: $score',
                    style: GoogleFonts.outfit(
                        fontSize: 12, color: Colors.grey.shade500)),
                const SizedBox(width: 8),
                Text('·',
                    style:
                        TextStyle(color: Colors.grey.shade400, fontSize: 12)),
                const SizedBox(width: 8),
                Text(time,
                    style: GoogleFonts.outfit(
                        fontSize: 12, color: Colors.grey.shade400)),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: percent,
                  minHeight: 5,
                  backgroundColor: Colors.grey.shade100,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          Icon(Icons.chevron_right_rounded,
              color: Colors.grey.shade300, size: 22),
        ]),
      );

  Widget _feedbackCard() => Container(
        padding: const EdgeInsets.all(18),
        decoration: _cardDecoration(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF00897B).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.rate_review_outlined,
                  color: Color(0xFF00897B), size: 18),
            ),
            const SizedBox(width: 10),
            Text('How was your last assessment?',
                style: GoogleFonts.outfit(
                    fontSize: 14, fontWeight: FontWeight.w600,
                    color: const Color(0xFF1A1F36))),
          ]),
          const SizedBox(height: 14),
          TextField(
            controller: _feedbackCtrl,
            maxLines: 3,
            style: GoogleFonts.outfit(fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Share your thoughts...',
              hintStyle: GoogleFonts.outfit(
                  color: Colors.grey.shade400, fontSize: 14),
              filled: true,
              fillColor: const Color(0xFFF5F6FA),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade200),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade200),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                    color: Color(0xFF3949AB), width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: () {
                if (_feedbackCtrl.text.trim().isNotEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Row(children: [
                      const Icon(Icons.check_circle,
                          color: Colors.white, size: 18),
                      const SizedBox(width: 10),
                      Text('Feedback submitted!',
                          style: GoogleFonts.outfit(color: Colors.white)),
                    ]),
                    backgroundColor: const Color(0xFF00897B),
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    duration: const Duration(seconds: 2),
                  ));
                  _feedbackCtrl.clear();
                }
              },
              icon: const Icon(Icons.send_rounded, size: 16),
              label: Text('Submit',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00897B),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 12),
              ),
            ),
          ),
        ]),
      );

  // ── Shared UI Helpers ──────────────────────────────────────────────────

  Widget _sectionLabel(String title) => Text(
        title,
        style: GoogleFonts.outfit(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1A1F36)),
      );

  Widget _quickStat(String value, String label, IconData icon, Color color) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: color.withOpacity(0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4)),
            ],
            border: Border.all(color: color.withOpacity(0.12)),
          ),
          child: Column(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 8),
            Text(value,
                style: GoogleFonts.outfit(
                    fontSize: 20, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                    fontSize: 10,
                    color: Colors.grey.shade500,
                    fontWeight: FontWeight.w500)),
          ]),
        ),
      );

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      );
}
