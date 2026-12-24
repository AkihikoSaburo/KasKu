import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';
import '../state/settings_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/cloud_sync_card.dart';
import '../widgets/recurring_summary_card.dart';

/// Pengaturan: profil, tema, pintu masuk Pengeluaran wajib, mata uang default,
/// dan akun. Tema & mata uang disimpan lewat [SettingsState] ke
/// shared_preferences, jadi tetap terpakai setelah aplikasi ditutup.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          const _ProfileCard(),
          const _SectionLabel('Tampilan'),
          const _ThemeSwitcher(),
          const _SectionLabel('Transaksi'),
          _RowCard(
            icon: Icons.repeat,
            title: 'Pengeluaran wajib',
            subtitle: 'Tagihan rutin: kos, listrik, WiFi',
            onTap: () => RecurringSummaryCard.open(context),
          ),
          const SizedBox(height: 16),
          const _RowCard(
            icon: Icons.monetization_on_outlined,
            title: 'Mata uang default',
            subtitle: 'Dipakai saat menambah transaksi baru',
            trailing: _CurrencyPicker(),
          ),
          const _SectionLabel('Akun'),
          const _AccountCard(),
          const SizedBox(height: 16),
          const CloudSyncCard(),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 16),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final email = context.select<AuthState, String?>((s) => s.email);
    final hasEmail = email != null && email.isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 24,
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.primary,
                child: hasEmail
                    ? Text(
                        email[0].toUpperCase(),
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      )
                    : const Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasEmail ? email : 'Belum masuk',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall,
                  ),
                  Text(
                    'Akun KasKu',
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pilihan tema Sistem / Terang / Gelap dalam satu kartu.
class _ThemeSwitcher extends StatelessWidget {
  const _ThemeSwitcher();

  static const _options = [
    (ThemeMode.system, 'Sistem'),
    (ThemeMode.light, 'Terang'),
    (ThemeMode.dark, 'Gelap'),
  ];

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<SettingsState, ThemeMode>(
      (s) => s.themeMode,
    );
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final (mode, label) in _options)
              Expanded(
                child: _ThemeSegment(
                  label: label,
                  selected: mode == themeMode,
                  onTap: () => context.read<SettingsState>().setThemeMode(mode),
                  selectedColor: scheme.primary,
                  onSelectedColor: scheme.onPrimary,
                  unselectedColor: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ThemeSegment extends StatelessWidget {
  const _ThemeSegment({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.selectedColor,
    required this.onSelectedColor,
    required this.unselectedColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedColor;
  final Color onSelectedColor;
  final Color unselectedColor;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? selectedColor : Colors.transparent,
              borderRadius: radius,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected ? onSelectedColor : unselectedColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartu satu baris: kotak ikon, judul + keterangan, lalu [trailing]
/// (bawaan: chevron jika [onTap] ada).
class _RowCard extends StatelessWidget {
  const _RowCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final trailing =
        this.trailing ??
        (onTap != null
            ? Icon(Icons.chevron_right, color: scheme.onSurfaceVariant)
            : null);

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 24, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 12), trailing],
            ],
          ),
        ),
      ),
    );
  }
}

class _CurrencyPicker extends StatelessWidget {
  const _CurrencyPicker();

  @override
  Widget build(BuildContext context) {
    final currency = context.select<SettingsState, String>(
      (s) => s.defaultCurrency,
    );
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return PopupMenuButton<String>(
      tooltip: 'Pilih mata uang default',
      initialValue: currency,
      onSelected: (v) => context.read<SettingsState>().setDefaultCurrency(v),
      itemBuilder: (_) => [
        for (final c in kSupportedCurrencies)
          PopupMenuItem(value: c, child: Text(c)),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.fromLTRB(10, 0, 6, 0),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              currency,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.expand_more, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = KasKuColors.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            _AccountRow(
              icon: Icons.info_outline,
              label: 'Tentang KasKu',
              color: scheme.onSurface,
              trailing: Icon(
                Icons.chevron_right,
                color: scheme.onSurfaceVariant,
              ),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'KasKu',
                applicationVersion: '1.0.0',
                applicationLegalese: 'Proyek akhir Pemrograman Mobile',
              ),
            ),
            Divider(
              height: 1,
              thickness: 1,
              indent: 16,
              endIndent: 16,
              color: scheme.outlineVariant,
            ),
            _AccountRow(
              icon: Icons.logout,
              iconColor: colors.danger,
              label: 'Keluar',
              color: colors.dangerText,
              onTap: () => context.read<AuthState>().logout(),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.iconColor,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color? iconColor;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              Icon(icon, color: iconColor ?? color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: color),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
