import 'package:flutter/foundation.dart';

import '../storage/session_storage.dart';

/// Kerangka state autentikasi. Masih DUMMY: login/register selalu berhasil
/// setelah jeda singkat. Akan diisi Firebase Auth nanti tanpa mengubah UI.
///
/// Sesi (email yang login) disimpan lewat [SessionStorage], jadi pengguna
/// tidak perlu login lagi saat membuka aplikasi berikutnya.
class AuthState extends ChangeNotifier {
  AuthState({
    bool initiallyLoggedIn = false,
    String? initialEmail,
    SessionStorage? sessionStorage,
  }) : _session = sessionStorage ?? InMemorySessionStorage() {
    final savedEmail = _session.readEmail();
    _isLoggedIn = initiallyLoggedIn || savedEmail != null;
    _email = initialEmail ?? savedEmail;
  }

  final SessionStorage _session;
  late bool _isLoggedIn;
  String? _email;
  bool _isLoading = false;
  String? _error;

  bool get isLoggedIn => _isLoggedIn;
  String? get email => _email;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> login(String email, String password) async {
    await _run(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await _signIn(email);
    });
  }

  Future<void> register(String email, String password) async {
    await _run(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await _signIn(email);
    });
  }

  Future<void> logout() async {
    _isLoggedIn = false;
    _email = null;
    notifyListeners();
    await _session.clear();
  }

  Future<void> _signIn(String email) async {
    // Disimpan dulu: kalau gagal, _run menampilkan error dan tetap belum masuk.
    await _session.saveEmail(email);
    _email = email;
    _isLoggedIn = true;
  }

  Future<void> _run(Future<void> Function() action) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await action();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
