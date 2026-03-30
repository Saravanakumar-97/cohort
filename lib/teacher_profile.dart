import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'login.dart';

class TeacherProfilePage extends StatefulWidget {
  final String username;
  const TeacherProfilePage({super.key, required this.username});

  @override
  State<TeacherProfilePage> createState() => _TeacherProfilePageState();
}

class _TeacherProfilePageState extends State<TeacherProfilePage>
    with SingleTickerProviderStateMixin {
  // ── State ──────────────────────────────────────────────────────────────
  Map<String, dynamic>? _userData;
  bool _loading  = true;
  bool _isEditing = false;
  bool _isSaving  = false;

  // ── Animation ──────────────────────────────────────────────────────────
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  // ── Editable Controllers ───────────────────────────────────────────────
  final _nameCtrl       = TextEditingController();
  final _departmentCtrl = TextEditingController();
  final _subjectsCtrl   = TextEditingController();
  final _experienceCtrl = TextEditingController();
  final _phoneCtrl      = TextEditingController();
  final _designationCtrl = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 600));
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _fetchProfile();
  }

  @override
  void dispose() {
    _animController.dispose();
    _nameCtrl.dispose(); _departmentCtrl.dispose();
    _subjectsCtrl.dispose(); _experienceCtrl.dispose();
    _phoneCtrl.dispose(); _designationCtrl.dispose();
    super.dispose();
  }

  // ── Firestore ──────────────────────────────────────────────────────────
  Future<void> _fetchProfile() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        final doc = await FirebaseFirestore.instance
            .collection('users').doc(uid).get();
        if (doc.exists && mounted) {
          final data = doc.data()!;
          setState(() {
            _userData = data;
            _populateControllers(data);
            _loading = false;
          });
          _animController.forward();
          return;
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _loading = false);
      _animController.forward();
    }
  }

  void _populateControllers(Map<String, dynamic> data) {
    _nameCtrl.text        = data['name']        ?? '';
    _departmentCtrl.text  = data['department']   ?? 'AI & ML';
    _subjectsCtrl.text    = data['subjects']     ?? 'ML, DL, Python';
    _experienceCtrl.text  = data['experience']   ?? '5+ Years';
    _phoneCtrl.text       = data['phone']        ?? '';
    _designationCtrl.text = data['designation']  ?? 'Assistant Professor';
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        final updated = {
          'name':        _nameCtrl.text.trim(),
          'department':  _departmentCtrl.text.trim(),
          'subjects':    _subjectsCtrl.text.trim(),
          'experience':  _experienceCtrl.text.trim(),
          'phone':       _phoneCtrl.text.trim(),
          'designation': _designationCtrl.text.trim(),
        };
        await FirebaseFirestore.instance
            .collection('users').doc(uid).update(updated);
        setState(() {
          _userData  = {...?_userData, ...updated};
          _isEditing = false;
          _isSaving  = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Text('Profile saved!',
                    style: GoogleFonts.outfit(color: Colors.white)),
              ]),
              backgroundColor: Colors.green.shade600,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: ${e.toString()}',
                style: GoogleFonts.outfit(color: Colors.white)),
            backgroundColor: Colors.red.shade600,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    }
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const LoginPage()), (_) => false);
  }

  // ── Build ──────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final name  = _nameCtrl.text.isNotEmpty
        ? _nameCtrl.text
        : widget.username.split('@')[0];
    final email = _userData?['email'] ?? widget.username;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: Form(
        key: _formKey,
        child: CustomScrollView(
          slivers: [
            // ── App Bar ─────────────────────────────────────────────
            SliverAppBar(
              expandedHeight: 230,
              pinned: true,
              backgroundColor: const Color(0xFF1A237E),
              foregroundColor: Colors.white,
              actions: [
                if (_isSaving)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    ),
                  )
                else if (_isEditing) ...[
                  TextButton.icon(
                    onPressed: () {
                      _populateControllers(_userData ?? {});
                      setState(() => _isEditing = false);
                    },
                    icon: const Icon(Icons.close, color: Colors.white70,
                        size: 18),
                    label: Text('Cancel',
                        style: GoogleFonts.outfit(color: Colors.white70)),
                  ),
                  TextButton.icon(
                    onPressed: _saveProfile,
                    icon: const Icon(Icons.check, color: Colors.white,
                        size: 18),
                    label: Text('Save',
                        style: GoogleFonts.outfit(
                            color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                ] else ...[
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit Profile',
                    onPressed: () => setState(() => _isEditing = true),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout_rounded),
                    tooltip: 'Sign Out',
                    onPressed: _signOut,
                  ),
                ],
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF1A237E), Color(0xFF283593)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -40, top: -40,
                        child: Container(
                          width: 180, height: 180,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.05)),
                        ),
                      ),
                      Positioned(
                        left: -30, bottom: -30,
                        child: Container(
                          width: 140, height: 140,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.04)),
                        ),
                      ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(height: 52),
                          Container(
                            width: 84, height: 84,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFF5C6BC0), Color(0xFF3949AB)]),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.25),
                                  blurRadius: 18, offset: const Offset(0, 6)),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                name.isNotEmpty ? name[0].toUpperCase() : 'T',
                                style: GoogleFonts.outfit(
                                  fontSize: 34, fontWeight: FontWeight.bold,
                                  color: Colors.white),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(name,
                              style: GoogleFonts.outfit(
                                  fontSize: 20, fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                          const SizedBox(height: 4),
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF6C63FF).withOpacity(0.35),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: Colors.white.withOpacity(0.3)),
                              ),
                              child: Text('⭐  TEACHER',
                                  style: GoogleFonts.outfit(
                                      fontSize: 11, color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 1.2)),
                            ),
                            if (_isEditing) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withOpacity(0.8),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text('EDITING',
                                    style: GoogleFonts.outfit(
                                        fontSize: 11, color: Colors.black87,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.2)),
                              ),
                            ],
                          ]),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Content ─────────────────────────────────────────────
            SliverToBoxAdapter(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.only(top: 80),
                      child: Center(
                          child: CircularProgressIndicator(
                              color: Color(0xFF1A237E))),
                    )
                  : FadeTransition(
                      opacity: _fadeAnim,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_isEditing) _editingBanner(),
                            if (_isEditing) const SizedBox(height: 16),

                            // ── Personal Info ──────────────────────
                            _sectionTitle('Personal Information'),
                            const SizedBox(height: 12),
                            _card([
                              _fieldRow(Icons.person_outline, 'Full Name',
                                  _nameCtrl, 'Enter full name'),
                              _divider(),
                              _readOnlyRow(
                                  Icons.email_outlined, 'Email', email),
                              _divider(),
                              _fieldRow(Icons.phone_outlined, 'Phone',
                                  _phoneCtrl, 'Enter phone number',
                                  keyboardType: TextInputType.phone,
                                  isRequired: false),
                              _divider(),
                              _fieldRow(Icons.work_outline_rounded,
                                  'Designation', _designationCtrl,
                                  'e.g. Assistant Professor'),
                            ]),

                            const SizedBox(height: 24),

                            // ── Professional Info ──────────────────
                            _sectionTitle('Professional Details'),
                            const SizedBox(height: 12),
                            _card([
                              _fieldRow(Icons.class_outlined, 'Department',
                                  _departmentCtrl, 'e.g. AI & ML'),
                              _divider(),
                              _fieldRow(Icons.menu_book_outlined,
                                  'Subjects Handled', _subjectsCtrl,
                                  'e.g. ML, DL, Python'),
                              _divider(),
                              _fieldRow(Icons.history_edu_outlined,
                                  'Experience', _experienceCtrl,
                                  'e.g. 5+ Years'),
                              _divider(),
                              _readOnlyRow(Icons.location_city_outlined,
                                  'Institution',
                                  'SNS College of Technology'),
                            ]),

                            const SizedBox(height: 24),

                            // ── Teaching Stats ─────────────────────
                            if (!_isEditing) ...[
                              _sectionTitle('Teaching Overview'),
                              const SizedBox(height: 12),
                              Row(children: [
                                _statCard('40', 'Students',
                                    Icons.people_alt_outlined,
                                    const Color(0xFF1A237E)),
                                const SizedBox(width: 12),
                                _statCard('12', 'Tests',
                                    Icons.assignment_outlined, Colors.teal),
                                const SizedBox(width: 12),
                                _statCard('72%', 'Avg Score',
                                    Icons.bar_chart_rounded, Colors.orange),
                              ]),
                              const SizedBox(height: 24),

                              // ── Recent Activity ──────────────────
                              _sectionTitle('Recent Activity'),
                              const SizedBox(height: 12),
                              _card([
                                _activityRow(
                                    Icons.upload_file_rounded, Colors.blue,
                                    'Uploaded notes: Physics Chapter 3',
                                    '2 days ago'),
                                _divider(),
                                _activityRow(
                                    Icons.quiz_outlined, Colors.green,
                                    'Published test: Laws of Motion (40 marks)',
                                    '3 days ago'),
                                _divider(),
                                _activityRow(
                                    Icons.people_outline, Colors.purple,
                                    '38 students submitted assessments',
                                    '4 days ago'),
                              ]),
                              const SizedBox(height: 24),
                            ],

                            // ── Save / Sign Out ────────────────────
                            if (_isEditing)
                              _saveButton()
                            else
                              _signOutButton(),
                            const SizedBox(height: 28),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Widget Helpers ─────────────────────────────────────────────────────

  Widget _editingBanner() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.amber.shade300),
        ),
        child: Row(children: [
          Icon(Icons.edit_note_rounded,
              color: Colors.amber.shade700, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'You are in edit mode. Tap fields to change, then press Save.',
              style: GoogleFonts.outfit(
                  fontSize: 13, color: Colors.amber.shade800),
            ),
          ),
        ]),
      );

  Widget _sectionTitle(String title) => Text(title,
      style: GoogleFonts.outfit(
          fontSize: 15, fontWeight: FontWeight.w700,
          color: Colors.grey.shade700));

  Widget _card(List<Widget> children) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(children: children),
      );

  Widget _divider() => const Divider(height: 1, indent: 18, endIndent: 18);

  Widget _fieldRow(
    IconData icon, String label,
    TextEditingController ctrl, String hint, {
    TextInputType keyboardType = TextInputType.text,
    bool isRequired = true,
  }) =>
      AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF1A237E), size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: _isEditing
                  ? TextFormField(
                      controller: ctrl,
                      keyboardType: keyboardType,
                      validator: isRequired
                          ? (v) => (v == null || v.trim().isEmpty)
                              ? '$label is required'
                              : null
                          : null,
                      style: GoogleFonts.outfit(
                          fontSize: 14, color: Colors.grey.shade800),
                      decoration: InputDecoration(
                        labelText: label,
                        hintText: hint,
                        labelStyle: GoogleFonts.outfit(
                            fontSize: 12, color: Colors.grey.shade500),
                        hintStyle: GoogleFonts.outfit(
                            fontSize: 13, color: Colors.grey.shade400),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            vertical: 8, horizontal: 12),
                        filled: true,
                        fillColor: const Color(0xFFE8EAF6),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                              color: Color(0xFF9FA8DA)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                              color: Color(0xFF1A237E), width: 1.5),
                        ),
                        errorStyle: GoogleFonts.outfit(fontSize: 11),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label,
                            style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: Colors.grey.shade400)),
                        const SizedBox(height: 2),
                        Text(
                          ctrl.text.isNotEmpty ? ctrl.text : '—',
                          style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade800),
                        ),
                      ],
                    ),
            ),
            if (_isEditing)
              Icon(Icons.edit, size: 14,
                  color: Colors.indigo.shade300),
          ],
        ),
      );

  Widget _readOnlyRow(IconData icon, String label, String value) =>
      Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(children: [
          Icon(icon, color: const Color(0xFF1A237E), size: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: GoogleFonts.outfit(
                        fontSize: 12, color: Colors.grey.shade400)),
                const SizedBox(height: 2),
                Text(value,
                    style: GoogleFonts.outfit(
                        fontSize: 14, fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800)),
              ],
            ),
          ),
          if (_isEditing)
            Icon(Icons.lock_outline, size: 14,
                color: Colors.grey.shade400),
        ]),
      );

  Widget _activityRow(
          IconData icon, Color color, String text, String time) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text,
                    style: GoogleFonts.outfit(
                        fontSize: 13, fontWeight: FontWeight.w500,
                        color: Colors.grey.shade800)),
                const SizedBox(height: 3),
                Text(time,
                    style: GoogleFonts.outfit(
                        fontSize: 12, color: Colors.grey.shade400)),
              ],
            ),
          ),
        ]),
      );

  Widget _statCard(
          String value, String label, IconData icon, Color color) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10, offset: const Offset(0, 4)),
            ],
          ),
          child: Column(children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(value,
                style: GoogleFonts.outfit(
                    fontSize: 18, fontWeight: FontWeight.bold,
                    color: color)),
            const SizedBox(height: 3),
            Text(label,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                    fontSize: 10, color: Colors.grey.shade500)),
          ]),
        ),
      );

  Widget _saveButton() => SizedBox(
        width: double.infinity, height: 50,
        child: ElevatedButton.icon(
          onPressed: _isSaving ? null : _saveProfile,
          icon: _isSaving
              ? const SizedBox(
                  width: 18, height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.save_rounded, size: 20),
          label: Text(_isSaving ? 'Saving...' : 'Save Changes',
              style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w600, fontSize: 15)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1A237E),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            elevation: 0,
          ),
        ),
      );

  Widget _signOutButton() => SizedBox(
        width: double.infinity, height: 50,
        child: OutlinedButton.icon(
          onPressed: _signOut,
          icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
          label: Text('Sign Out',
              style: GoogleFonts.outfit(
                  color: Colors.redAccent, fontWeight: FontWeight.w600,
                  fontSize: 15)),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Colors.redAccent, width: 1.5),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        ),
      );
}
