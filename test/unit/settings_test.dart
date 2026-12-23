import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/state/settings_state.dart';
import 'package:kasku/storage/settings_storage.dart';
import 'package:kasku/storage/shared_prefs_settings_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  group('SettingsState', () {
    test('tanpa nilai tersimpan: tema sistem dan IDR', () {
      final state = SettingsState(InMemorySettingsStorage());
      expect(state.themeMode, ThemeMode.system);
      expect(state.defaultCurrency, 'IDR');
    });

    test('nilai awal dibaca dari storage', () {
      final state = SettingsState(
        InMemorySettingsStorage(
          themeMode: ThemeMode.dark,
          defaultCurrency: 'USD',
        ),
      );
      expect(state.themeMode, ThemeMode.dark);
      expect(state.defaultCurrency, 'USD');
    });

    test('setter menyimpan ke storage dan memberi tahu listener', () {
      final storage = InMemorySettingsStorage();
      final state = SettingsState(storage);
      var notified = 0;
      state.addListener(() => notified++);

      state.setThemeMode(ThemeMode.light);
      state.setDefaultCurrency('EUR');

      expect(notified, 2);
      expect(storage.readThemeMode(), ThemeMode.light);
      expect(storage.readDefaultCurrency(), 'EUR');
    });

    test('nilai sama tidak memberi tahu listener', () {
      final state = SettingsState(InMemorySettingsStorage());
      var notified = 0;
      state.addListener(() => notified++);

      state.setThemeMode(ThemeMode.system);
      state.setDefaultCurrency('IDR');

      expect(notified, 0);
    });
  });

  group('SharedPrefsSettingsStorage', () {
    setUp(() {
      // Platform palsu dari shared_preferences: tanpa plugin native.
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test(
      'nilai tersimpan terbaca lagi setelah aplikasi dibuka ulang',
      () async {
        final first = await SharedPrefsSettingsStorage.create();
        await first.saveThemeMode(ThemeMode.dark);
        await first.saveDefaultCurrency('SGD');

        // Instance baru = cache baru, dibaca ulang dari platform.
        final reopened = await SharedPrefsSettingsStorage.create();
        expect(reopened.readThemeMode(), ThemeMode.dark);
        expect(reopened.readDefaultCurrency(), 'SGD');
      },
    );

    test('nilai yang tidak dikenal diabaikan', () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            SharedPrefsSettingsStorage.themeModeKey: 'ungu',
            SharedPrefsSettingsStorage.defaultCurrencyKey: 'XYZ',
          });

      final storage = await SharedPrefsSettingsStorage.create();
      expect(storage.readThemeMode(), isNull);
      expect(storage.readDefaultCurrency(), isNull);

      final state = SettingsState(storage);
      expect(state.themeMode, ThemeMode.system);
      expect(state.defaultCurrency, 'IDR');
    });
  });
}
