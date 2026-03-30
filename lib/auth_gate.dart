import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login.dart';
import 'studentpanel.dart';
import 'teacherpanel.dart';

/// AuthGate checks Firebase auth state on startup.
/// If a user is already logged in (session persisted), it routes
/// them directly to their panel — no login needed.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  Future<String> _getUserRole(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      if (doc.exists && doc.data() != null) {
        return doc.data()!['role'] ?? 'student';
      }
    } catch (_) {}
    return 'student';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // While waiting for auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _SplashScreen();
        }

        // User is signed in — resolve their role
        if (snapshot.hasData && snapshot.data != null) {
          final user = snapshot.data!;
          return FutureBuilder<String>(
            future: _getUserRole(user.uid),
            builder: (context, roleSnapshot) {
              if (roleSnapshot.connectionState == ConnectionState.waiting) {
                return const _SplashScreen();
              }
              final role = roleSnapshot.data ?? 'student';
              if (role == 'teacher') {
                return TeacherPanel(username: user.email ?? '');
              }
              return StudentDashboard(username: user.email ?? '');
            },
          );
        }

        // Not signed in — show login
        return const LoginPage();
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF0F0C29),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              color: Color(0xFF6C63FF),
              strokeWidth: 2.5,
            ),
            SizedBox(height: 20),
            Text(
              'Eval X',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 18,
                letterSpacing: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
