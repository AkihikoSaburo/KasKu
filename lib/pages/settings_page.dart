import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';
import '../state/settings_state.dart';
import '../utils/format.dart';

/// Pengaturan tema & mata uang default. Untuk sekarang hanya disimpan di
/// [SettingsState] (memori); penyimpanan permanen ditambahkan nanti.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<SettingsState, ThemeMode>((s) => s.themeMode);
    final currency =
        context.select<SettingsState, String>((s) => s.defaultCurrency);
    final email = context.select<AuthState, String?>((s) => s.email);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text('Tampilan', style: text.titleSmall),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('Sistem'),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('Terang'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('Gelap'),
                ),
              ],
              showSelectedIcon: false,
              selected: {themeMode},
              onSelectionChanged: (s) =>
                  context.read<SettingsState>().setThemeMode(s.first),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text('Transaksi', style: text.titleSmall),
          ),
          ListTile(
            leading: const Icon(Icons.currency_exchange),
            title: const Text('Mata uang default'),
            subtitle: const Text('Dipakai saat menambah transaksi baru'),
            trailing: DropdownButton<String>(
              value: currency,
              underline: const SizedBox.shrink(),
              items: [
                for (final c in kSupportedCurrencies)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) {
                if (v != null) {
                  context.read<SettingsState>().setDefaultCurrency(v);
                }
              },
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text('Akun', style: text.titleSmall),
          ),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(email ?? 'Belum masuk', overflow: TextOverflow.ellipsis),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Keluar'),
            onTap: () => context.read<AuthState>().logout(),
          ),
          const Divider(),
          const AboutListTile(
            icon: Icon(Icons.info_outline),
            applicationName: 'KasKu',
            applicationVersion: '1.0.0',
            applicationLegalese: 'Proyek akhir Pemrograman Mobile',
          ),
        ],
      ),
    );
  }
}
