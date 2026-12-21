import 'package:flutter/foundation.dart';

/// Kerangka state autentikasi. Masih DUMMY: login/register selalu berhasil
/// setelah jeda singkat. Akan diisi Firebase Auth nanti tanpa mengubah UI.
class AuthState extends ChangeNotifier {
  AuthState({bool initiallyLoggedIn = false, String? initialEmail})
      : _isLoggedIn = initiallyLoggedIn,
        _email = initialEmail;

  bool _isLoggedIn;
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
      _email = email;
      _isLoggedIn = true;
    });
  }

  Future<void> register(String email, String password) async {
    await _run(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      _email = email;
      _isLoggedIn = true;
    });
  }

  Future<void> logout() async {
    _isLoggedIn = false;
    _email = null;
    notifyListeners();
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
