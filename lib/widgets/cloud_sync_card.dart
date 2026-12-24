import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/transaction_model.dart';
import '../services/cloud_transaction_service.dart';
import '../services/sync_service.dart';
import '../utils/format.dart';

/// Kartu "Data di cloud" di Pengaturan.
///
/// Membaca LANGSUNG dari Firestore lewat [StreamBuilder], jadi jumlahnya
/// ter-update realtime saat dokumen bertambah/berkurang (juga kalau diubah
/// dari Firebase Console). Menangani 4 kondisi: loading, error, kosong, ada
/// data.
class CloudSyncCard extends StatefulWidget {
  const CloudSyncCard({super.key});

  @override
  State<CloudSyncCard> createState() => _CloudSyncCardState();
}

class _CloudSyncCardState extends State<CloudSyncCard> {
  CloudTransactionService? _cloud;
  Stream<List<TransactionModel>>? _stream;

  @override
  Widget build(BuildContext context) {
    final cloud = context.watch<CloudTransactionService?>();
    // Stream disimpan supaya tidak berlangganan ulang di setiap rebuild;
    // dibuat ulang hanya kalau pengguna (uid) berganti.
    if (!identical(cloud, _cloud)) {
      _cloud = cloud;
      _stream = cloud?.watchAll();
    }

    final canSync = context.watch<SyncController?>() != null;
    final syncButton = canSync ? const _SyncNowButton() : null;

    final stream = _stream;
    if (stream == null) {
      return const _CloudTile(
        icon: Icons.cloud_off_outlined,
        title: 'Sinkronisasi cloud belum aktif',
        subtitle: 'Masuk dengan akun untuk menyimpan data di cloud',
      );
    }

    return StreamBuilder<List<TransactionModel>>(
      stream: stream,
      builder: (context, snapshot) {
        // 1. Error (mis. ditolak Security Rules)
        if (snapshot.hasError) {
          return _CloudTile(
            icon: Icons.error_outline,
            title: 'Gagal membaca data cloud',
            subtitle: _errorText(snapshot.error),
            isError: true,
            trailing: syncButton,
          );
        }
        // 2. Loading (belum ada data pertama)
        if (!snapshot.hasData) {
          return const _CloudTile(
            icon: Icons.cloud_sync_outlined,
            title: 'Memuat data cloud…',
            subtitle: 'Menghubungkan ke Firestore',
            loading: true,
          );
        }
        final items = snapshot.data!;
        // 3. Kosong
        if (items.isEmpty) {
          return _CloudTile(
            icon: Icons.cloud_outlined,
            title: 'Belum ada transaksi di cloud',
            subtitle: 'Transaksi baru akan terkirim otomatis saat online',
            trailing: syncButton,
          );
        }
        // 4. Ada data
        final latest = items
            .map((t) => t.updatedAt)
            .reduce((a, b) => a.isAfter(b) ? a : b);
        return _CloudTile(
          icon: Icons.cloud_done_outlined,
          title: '${items.length} transaksi tersimpan di cloud',
          subtitle: 'Terakhir diperbarui ${formatShortDate(latest)}',
          trailing: syncButton,
        );
      },
    );
  }

  static String _errorText(Object? error) {
    final text = error.toString();
    if (text.contains('permission-denied')) {
      return 'Akses ditolak oleh Security Rules';
    }
    if (text.contains('unavailable')) return 'Tidak ada koneksi internet';
    return text;
  }
}

class _CloudTile extends StatelessWidget {
  const _CloudTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.loading = false,
    this.isError = false,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool loading;
  final bool isError;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final accent = isError ? scheme.error : scheme.primary;
    final accentBg = isError ? scheme.errorContainer : scheme.primaryContainer;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accentBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: loading
                  ? Padding(
                      padding: const EdgeInsets.all(10),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accent,
                      ),
                    )
                  : Icon(icon, size: 24, color: accent),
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
                      color: isError ? scheme.error : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing case final trailing?) ...[
              const SizedBox(width: 8),
              trailing,
            ],
          ],
        ),
      ),
    );
  }
}

/// Tombol "Sinkronkan sekarang": kirim semua draft tanpa menunggu pemicu
/// otomatis. Berguna untuk demo offline → online.
class _SyncNowButton extends StatefulWidget {
  const _SyncNowButton();

  @override
  State<_SyncNowButton> createState() => _SyncNowButtonState();
}

class _SyncNowButtonState extends State<_SyncNowButton> {
  bool _busy = false;

  Future<void> _sync() async {
    final controller = context.read<SyncController?>();
    if (controller == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final result = await controller.syncNow();
    if (mounted) setState(() => _busy = false);
    final String message;
    if (result.queued) {
      message = 'Sinkronisasi masih berjalan, sisanya dikirim setelah ini';
    } else if (result.failed > 0) {
      message =
          '${result.sent} terkirim, ${result.failed} gagal (dicoba lagi nanti)';
    } else if (result.restoreFailed) {
      message = 'Gagal mengambil data dari cloud, dicoba lagi otomatis';
    } else if (result.restored > 0) {
      message = '${result.restored} transaksi dipulihkan dari cloud';
    } else if (result.sent > 0) {
      message = '${result.sent} transaksi terkirim ke cloud';
    } else {
      message = 'Semua transaksi sudah tersinkron';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (_busy) {
      return const SizedBox(
        width: 40,
        height: 40,
        child: Padding(
          padding: EdgeInsets.all(10),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return IconButton(
      tooltip: 'Sinkronkan sekarang',
      icon: const Icon(Icons.sync),
      onPressed: _sync,
    );
  }
}
