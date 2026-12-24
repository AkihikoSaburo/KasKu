import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';

/// State autentikasi. Menerima [AuthService] lewat constructor, sama seperti
/// state lain menerima repository: main.dart memberi `FirebaseAuthService`,
/// test memberi [InMemoryAuthService].
///
/// Status masuk/keluar mengikuti `authStateChanges()`, jadi sesi yang
/// dipulihkan Firebase saat aplikasi dibuka ulang langsung terbaca, dan
/// Login ↔ Beranda berpindah otomatis lewat `AuthGate`.
class AuthState extends ChangeNotifier {
  AuthState(this._service) : _user = _service.currentUser {
    // Kalau pengguna sudah diketahui (mis. startLoggedIn di test), tidak perlu
    // menunggu event pertama.
    _initializing = _user == null;
    _sub = _service.authStateChanges().listen(_onUser);
  }

  final AuthService _service;
  late final StreamSubscription<AuthUser?> _sub;

  AuthUser? _user;
  late bool _initializing;
  bool _isLoading = false;
  String? _error;

  /// true sampai status sesi pertama diketahui. `AuthGate` menampilkan
  /// loading selama ini supaya halaman Login tidak berkedip.
  bool get isInitializing => _initializing;
  bool get isLoggedIn => _user != null;
  String? get email => _user?.email;
  String? get uid => _user?.uid;
  bool get isLoading => _isLoading;

  /// Pesan error terakhir (bahasa Indonesia), null kalau berhasil.
  String? get error => _error;

  void _onUser(AuthUser? user) {
    if (user == _user && !_initializing) return;
    _user = user;
    _initializing = false;
    notifyListeners();
  }

  Future<void> login(String email, String password) =>
      _run(() => _service.signIn(email, password));

  Future<void> register(String email, String password) =>
      _run(() => _service.register(email, password));

  /// Masuk dengan Google. Kalau dibatalkan pengguna, [error] tetap null.
  Future<void> loginWithGoogle() => _run(_service.signInWithGoogle);

  Future<void> logout() => _run(_service.signOut);

  Future<void> _run(Future<void> Function() action) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      // Perbarui langsung, tidak menunggu event stream, supaya pemanggil yang
      // mengecek isLoggedIn setelah await sudah melihat nilai terbaru.
      _user = _service.currentUser;
      _initializing = false;
    } on AuthException catch (e) {
      if (e.code != AuthException.canceled) _error = e.message;
    } catch (e) {
      _error = 'Terjadi kesalahan: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
