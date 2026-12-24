import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/services/auth_service.dart';
import 'package:kasku/state/auth_state.dart';

/// Biarkan event stream (authStateChanges) diproses.
Future<void> flush() => Future<void>.delayed(Duration.zero);

void main() {
  group('AuthState + InMemoryAuthService', () {
    test('belum ada sesi: menunggu event pertama lalu belum login', () async {
      final auth = AuthState(InMemoryAuthService());
      expect(auth.isInitializing, isTrue);

      await flush();
      expect(auth.isInitializing, isFalse);
      expect(auth.isLoggedIn, isFalse);
      expect(auth.email, isNull);
      auth.dispose();
    });

    test('sesi sudah ada (mis. dipulihkan Firebase): langsung login', () {
      final auth = AuthState(
        InMemoryAuthService(signedInAs: InMemoryAuthService.demoUser),
      );
      expect(auth.isInitializing, isFalse);
      expect(auth.isLoggedIn, isTrue);
      expect(auth.email, 'demo@kasku.id');
      expect(auth.uid, 'demo-uid');
      auth.dispose();
    });

    test('daftar → keluar → masuk lagi', () async {
      final service = InMemoryAuthService(accounts: {});
      final auth = AuthState(service);
      await flush();

      await auth.register('baru@kasku.id', 'rahasia1');
      expect(auth.error, isNull);
      expect(auth.isLoggedIn, isTrue);
      expect(auth.email, 'baru@kasku.id');

      await auth.logout();
      expect(auth.isLoggedIn, isFalse);

      await auth.login('baru@kasku.id', 'rahasia1');
      expect(auth.isLoggedIn, isTrue);
      expect(auth.uid, isNotNull);
      auth.dispose();
    });

    test('password salah: tetap belum login dan error berbahasa Indonesia',
        () async {
      final auth = AuthState(
        InMemoryAuthService(accounts: {'tes@kasku.id': 'rahasia1'}),
      );
      await flush();

      await auth.login('tes@kasku.id', 'salah123');
      expect(auth.isLoggedIn, isFalse);
      expect(auth.error, 'Email atau password salah');
      expect(auth.isLoading, isFalse);
      auth.dispose();
    });

    test('email sudah terdaftar', () async {
      final auth = AuthState(
        InMemoryAuthService(accounts: {'tes@kasku.id': 'rahasia1'}),
      );
      await flush();

      await auth.register('tes@kasku.id', 'rahasia2');
      expect(auth.isLoggedIn, isFalse);
      expect(auth.error, 'Email sudah terdaftar');
      auth.dispose();
    });

    test('masuk dengan Google → keluar', () async {
      final auth = AuthState(InMemoryAuthService());
      await flush();

      await auth.loginWithGoogle();
      expect(auth.error, isNull);
      expect(auth.uid, InMemoryAuthService.googleUser.uid);
      expect(auth.email, InMemoryAuthService.googleUser.email);

      await auth.logout();
      expect(auth.isLoggedIn, isFalse);
      auth.dispose();
    });

    test('Google dibatalkan pengguna: belum login dan tanpa pesan error',
        () async {
      final auth = AuthState(
        InMemoryAuthService(googleError: AuthException.canceled),
      );
      await flush();

      await auth.loginWithGoogle();
      expect(auth.isLoggedIn, isFalse);
      expect(auth.error, isNull);
      expect(auth.isLoading, isFalse);
      auth.dispose();
    });

    test('Google gagal: error berbahasa Indonesia', () async {
      final auth = AuthState(InMemoryAuthService(googleError: 'google-failed'));
      await flush();

      await auth.loginWithGoogle();
      expect(auth.isLoggedIn, isFalse);
      expect(auth.error, startsWith('Gagal masuk dengan Google'));
      auth.dispose();
    });

    test('perubahan sesi dari luar (stream) ikut terbaca', () async {
      final service = InMemoryAuthService();
      final auth = AuthState(service);
      await flush();

      await service.signIn('lain@kasku.id', 'apa saja');
      await flush();
      expect(auth.isLoggedIn, isTrue);
      expect(auth.email, 'lain@kasku.id');
      auth.dispose();
    });
  });

  group('authErrorMessage', () {
    test('kode Firebase → pesan bahasa Indonesia', () {
      expect(authErrorMessage('invalid-credential'), 'Email atau password salah');
      expect(authErrorMessage('wrong-password'), 'Email atau password salah');
      expect(authErrorMessage('user-not-found'), 'Email atau password salah');
      expect(authErrorMessage('email-already-in-use'), 'Email sudah terdaftar');
      expect(authErrorMessage('weak-password'), 'Password minimal 6 karakter');
      expect(
          authErrorMessage('network-request-failed'), 'Tidak ada koneksi internet');
      expect(authErrorMessage('unknown'), contains('ganti jaringan'));
      expect(authErrorMessage('kode-aneh'), contains('kode-aneh'));
    });
  });
}
