import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Sign in with email and password.
  /// Returns a map with 'user' and 'role' (student | teacher).
  Future<Map<String, dynamic>> signIn(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    final uid = credential.user!.uid;
    final doc = await _firestore.collection('users').doc(uid).get();

    String role = 'student'; // default role
    if (doc.exists && doc.data() != null) {
      role = doc.data()!['role'] ?? 'student';
    }

    return {
      'user': credential.user,
      'role': role,
    };
  }

  /// Sign out the current user.
  Future<void> signOut() async {
    await _auth.signOut();
  }

  /// The currently signed-in user, or null.
  User? get currentUser => _auth.currentUser;

  /// Stream that emits on auth state changes.
  Stream<User?> get authStateChanges => _auth.authStateChanges();
}
