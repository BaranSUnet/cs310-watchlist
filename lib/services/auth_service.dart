import 'package:firebase_auth/firebase_auth.dart';

class AuthAccount {
  const AuthAccount(this.uid);

  final String uid;
}

abstract interface class AuthService {
  Stream<AuthAccount?> get session;
  Future<void> login(String email, String password);
  Future<void> signUp(String email, String password);
  Future<void> logout();
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService(this._auth);

  final FirebaseAuth _auth;

  @override
  Stream<AuthAccount?> get session => _auth.authStateChanges().map(
    (user) => user == null ? null : AuthAccount(user.uid),
  );

  @override
  Future<void> login(String email, String password) => _run(
    () => _auth.signInWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<void> signUp(String email, String password) => _run(
    () =>
        _auth.createUserWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<void> logout() => _run(_auth.signOut);

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (error) {
      final message = switch (error.code) {
        'wrong-password' ||
        'invalid-credential' ||
        'user-not-found' => 'Check your email and password.',
        'email-already-in-use' => 'An account already uses this email.',
        'weak-password' => 'Choose a stronger password.',
        'invalid-email' => 'Enter a valid email address.',
        'network-request-failed' =>
          'Check your internet connection and try again.',
        'too-many-requests' => 'Too many attempts. Try again in a moment.',
        'operation-not-allowed' => 'Email sign-in is disabled in Firebase.',
        _ => 'Could not complete that request. Try again.',
      };
      throw AuthFailure(message);
    }
  }
}
