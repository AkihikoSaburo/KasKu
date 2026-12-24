import 'package:firebase_auth/firebase_auth.dart';

import 'auth_service.dart';

/// [AuthService] berbasis Firebase Auth (email + password).
///
/// Hanya dibuat di main.dart. Firebase menyimpan sesinya sendiri, jadi
/// pengguna tetap masuk setelah aplikasi ditutup sampai menekan Keluar.
class FirebaseAuthService extends AuthService {
  FirebaseAuthService(this._auth);

  final FirebaseAuth _auth;

  static AuthUser? _map(User? user) =>
      user == null ? null : AuthUser(uid: user.uid, email: user.email);

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  // authStateChanges() Firebase sudah memancarkan nilai awal saat di-listen.
  @override
  Stream<AuthUser?> authStateChanges() => _auth.authStateChanges().map(_map);

  @override
  Future<void> signIn(String email, String password) => _guard(() =>
      _auth.signInWithEmailAndPassword(email: email, password: password));

  @override
  Future<void> register(String email, String password) => _guard(() =>
      _auth.createUserWithEmailAndPassword(email: email, password: password));

  @override
  Future<void> signOut() => _auth.signOut();

  /// Ubah [FirebaseAuthException] menjadi [AuthException] berbahasa
  /// Indonesia.
  Future<void> _guard(Future<UserCredential> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.code, authErrorMessage(e.code));
    }
  }
}
