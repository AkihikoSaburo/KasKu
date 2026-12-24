import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_service.dart';

/// [AuthService] berbasis Firebase Auth (email + password, dan Google).
///
/// Hanya dibuat di main.dart. Firebase menyimpan sesinya sendiri, jadi
/// pengguna tetap masuk setelah aplikasi ditutup sampai menekan Keluar.
class FirebaseAuthService extends AuthService {
  FirebaseAuthService(this._auth, this._google);

  final FirebaseAuth _auth;
  final GoogleSignIn _google;

  /// `initialize()` hanya boleh dipanggil sekali, jadi hasilnya disimpan.
  /// Client ID dibaca dari `google-services.json`.
  late final Future<void> _googleReady = _google.initialize();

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

  /// 1. Pengguna memilih akun di dialog Google → dapat ID token.
  /// 2. ID token ditukar menjadi sesi Firebase, jadi `uid`, Firestore, dan
  ///    Security Rules bekerja sama seperti login email.
  @override
  Future<void> signInWithGoogle() async {
    final String? idToken;
    try {
      await _googleReady;
      idToken = (await _google.authenticate()).authentication.idToken;
    } on GoogleSignInException catch (e) {
      // SHA-1 yang belum terdaftar di Firebase juga bisa muncul sebagai
      // "canceled", jadi rinciannya dicatat untuk debugging.
      debugPrint('Login Google gagal: ${e.code.name} ${e.description}');
      final code = switch (e.code) {
        GoogleSignInExceptionCode.canceled => AuthException.canceled,
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          'google-not-configured',
        _ => 'google-failed',
      };
      throw AuthException(code, authErrorMessage(code));
    }
    await _guard(() => _auth
        .signInWithCredential(GoogleAuthProvider.credential(idToken: idToken)));
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    // Supaya pilihan akun muncul lagi di login Google berikutnya. Kalau gagal,
    // pengguna tetap sudah keluar dari KasKu.
    try {
      await _googleReady;
      await _google.signOut();
    } catch (e) {
      debugPrint('Keluar dari Google gagal: $e');
    }
  }

  /// Ubah [FirebaseAuthException] menjadi [AuthException] berbahasa
  /// Indonesia.
  Future<void> _guard(Future<UserCredential> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      // Untuk kode `unknown`, penyebab aslinya hanya ada di message.
      debugPrint('Firebase Auth gagal: ${e.code} ${e.message}');
      throw AuthException(e.code, authErrorMessage(e.code));
    }
  }
}
