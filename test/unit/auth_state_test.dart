import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/state/auth_state.dart';
import 'package:kasku/storage/session_storage.dart';
import 'package:kasku/storage/shared_prefs_session_storage.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  group('AuthState + sesi', () {
    test('tanpa sesi tersimpan: belum login', () {
      final auth = AuthState(sessionStorage: InMemorySessionStorage());
      expect(auth.isLoggedIn, isFalse);
      expect(auth.email, isNull);
    });

    test('sesi tersimpan: langsung login dengan email itu', () {
      final auth = AuthState(
        sessionStorage: InMemorySessionStorage(email: 'tes@kasku.id'),
      );
      expect(auth.isLoggedIn, isTrue);
      expect(auth.email, 'tes@kasku.id');
    });

    test('login menyimpan sesi, logout menghapusnya', () async {
      final session = InMemorySessionStorage();
      final auth = AuthState(sessionStorage: session);

      await auth.login('tes@kasku.id', 'rahasia1');
      expect(auth.isLoggedIn, isTrue);
      expect(session.readEmail(), 'tes@kasku.id');

      await auth.logout();
      expect(auth.isLoggedIn, isFalse);
      expect(session.readEmail(), isNull);
    });

    test('register juga menyimpan sesi', () async {
      final session = InMemorySessionStorage();
      final auth = AuthState(sessionStorage: session);

      await auth.register('baru@kasku.id', 'rahasia1');
      expect(session.readEmail(), 'baru@kasku.id');
    });
  });

  group('SharedPrefsSessionStorage', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test('login → buka ulang aplikasi → masih login', () async {
      final first = AuthState(
        sessionStorage: await SharedPrefsSessionStorage.create(),
      );
      await first.login('tes@kasku.id', 'rahasia1');

      final reopened = AuthState(
        sessionStorage: await SharedPrefsSessionStorage.create(),
      );
      expect(reopened.isLoggedIn, isTrue);
      expect(reopened.email, 'tes@kasku.id');
    });

    test('logout → buka ulang aplikasi → kembali ke Login', () async {
      final first = AuthState(
        sessionStorage: await SharedPrefsSessionStorage.create(),
      );
      await first.login('tes@kasku.id', 'rahasia1');
      await first.logout();

      final reopened = AuthState(
        sessionStorage: await SharedPrefsSessionStorage.create(),
      );
      expect(reopened.isLoggedIn, isFalse);
      expect(reopened.email, isNull);
    });
  });
}
