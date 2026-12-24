import 'dart:async';

/// Pengguna yang sedang masuk.
class AuthUser {
  const AuthUser({required this.uid, this.email});

  /// ID unik dari Firebase Auth. Dipakai sebagai folder data di Firestore
  /// (`users/{uid}/...`).
  final String uid;
  final String? email;

  @override
  bool operator ==(Object other) =>
      other is AuthUser && other.uid == uid && other.email == email;

  @override
  int get hashCode => Object.hash(uid, email);
}

/// Error autentikasi dengan pesan bahasa Indonesia yang siap ditampilkan.
class AuthException implements Exception {
  const AuthException(this.code, this.message);

  /// Pengguna menutup pilihan akun Google. Bukan kesalahan, jadi tidak perlu
  /// ditampilkan.
  static const String canceled = 'canceled';

  /// Kode asli dari Firebase, mis. `wrong-password`.
  final String code;

  /// Pesan untuk pengguna, mis. "Email atau password salah".
  final String message;

  @override
  String toString() => message;
}

/// Ubah kode error Firebase Auth menjadi pesan bahasa Indonesia.
String authErrorMessage(String code) {
  switch (code) {
    case 'invalid-credential':
    case 'wrong-password':
    case 'user-not-found':
    case 'invalid-login-credentials':
      return 'Email atau password salah';
    case 'email-already-in-use':
      return 'Email sudah terdaftar';
    case 'weak-password':
      return 'Password minimal 6 karakter';
    case 'invalid-email':
      return 'Format email tidak valid';
    case 'network-request-failed':
      return 'Tidak ada koneksi internet';
    case 'too-many-requests':
      return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi';
    case 'user-disabled':
      return 'Akun ini dinonaktifkan';
    case 'account-exists-with-different-credential':
      return 'Email ini sudah terdaftar dengan cara masuk lain';
    case 'google-not-configured':
    case 'operation-not-allowed':
      return 'Cara masuk ini belum diaktifkan';
    case 'google-failed':
      return 'Gagal masuk dengan Google. Periksa koneksi internet lalu coba lagi';
    case 'unknown':
      return 'Server tidak bisa dihubungi. Coba lagi atau ganti jaringan';
    default:
      return 'Gagal masuk ($code)';
  }
}

/// Kontrak autentikasi. UI dan [AuthState] hanya mengenal interface ini:
/// - `FirebaseAuthService` dipakai di main.dart (aplikasi sungguhan),
/// - [InMemoryAuthService] dipakai test dan sebagai default `AppProviders`,
///   sehingga test tidak bergantung pada plugin native Firebase.
abstract class AuthService {
  AuthUser? get currentUser;

  String? get currentEmail => currentUser?.email;

  /// Memancarkan pengguna saat ini begitu di-listen, lalu setiap kali
  /// berubah (masuk, keluar, sesi dipulihkan saat aplikasi dibuka ulang).
  Stream<AuthUser?> authStateChanges();

  /// Melempar [AuthException] kalau gagal.
  Future<void> signIn(String email, String password);

  /// Melempar [AuthException] kalau gagal. Berhasil = langsung masuk.
  Future<void> register(String email, String password);

  /// Masuk dengan akun Google. Akun baru dibuat otomatis saat pertama kali.
  /// Melempar [AuthException]; kodenya [AuthException.canceled] kalau
  /// pengguna membatalkan.
  Future<void> signInWithGoogle();

  Future<void> signOut();
}

/// Autentikasi di memori untuk test dan pengembangan tanpa Firebase.
///
/// Tanpa [accounts], email/password apa pun diterima (seperti auth dummy
/// sebelumnya). Dengan [accounts], password dicek sehingga error bisa diuji.
class InMemoryAuthService extends AuthService {
    InMemoryAuthService({AuthUser? signedInAs, this._accounts, this.googleError})
      : _user = signedInAs;

  /// Kalau diisi, [signInWithGoogle] gagal dengan kode ini.
  final String? googleError;

  /// Akun yang dipakai [signInWithGoogle].
  static const AuthUser googleUser =
      AuthUser(uid: 'google-uid', email: 'demo.google@gmail.com');

  /// Pengguna contoh untuk `AppProviders(startLoggedIn: true)`.
  static const AuthUser demoUser =
      AuthUser(uid: 'demo-uid', email: 'demo@kasku.id');

  AuthUser? _user;
  final Map<String, String>? _accounts;
  final _controller = StreamController<AuthUser?>.broadcast();

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _user;
    yield* _controller.stream;
  }

  void _set(AuthUser? user) {
    _user = user;
    _controller.add(user);
  }

  String _uidFor(String email) => 'uid-${email.toLowerCase()}';

  @override
  Future<void> signIn(String email, String password) async {
    final accounts = _accounts;
    if (accounts != null && accounts[email] != password) {
      throw AuthException('invalid-credential',
          authErrorMessage('invalid-credential'));
    }
    _set(AuthUser(uid: _uidFor(email), email: email));
  }

  @override
  Future<void> register(String email, String password) async {
    final accounts = _accounts;
    if (password.length < 6) {
      throw AuthException('weak-password', authErrorMessage('weak-password'));
    }
    if (accounts != null) {
      if (accounts.containsKey(email)) {
        throw AuthException(
            'email-already-in-use', authErrorMessage('email-already-in-use'));
      }
      accounts[email] = password;
    }
    _set(AuthUser(uid: _uidFor(email), email: email));
  }

  @override
  Future<void> signInWithGoogle() async {
    final code = googleError;
    if (code != null) throw AuthException(code, authErrorMessage(code));
    _set(googleUser);
  }

  @override
  Future<void> signOut() async => _set(null);
}
