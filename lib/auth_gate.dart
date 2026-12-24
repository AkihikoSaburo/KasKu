import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'pages/home_shell.dart';
import 'pages/login_page.dart';
import 'services/notification_service.dart';
import 'state/auth_state.dart';
import 'widgets/recurring_summary_card.dart';

/// Gerbang autentikasi: menampilkan Login atau Beranda sesuai sesi.
///
/// [AuthState] mendengarkan `authStateChanges()` Firebase, jadi:
/// - sesi yang tersimpan langsung dipakai saat aplikasi dibuka ulang,
/// - setelah masuk/daftar, Beranda tampil otomatis,
/// - setelah Keluar, Login tampil otomatis.
///
/// Setelah masuk, notifikasi push (FCM) dimulai untuk uid tersebut.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final initializing =
        context.select<AuthState, bool>((s) => s.isInitializing);
    final uid = context.select<AuthState, String?>((s) => s.uid);

    if (initializing) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (uid == null) return const LoginPage();
    return _NotificationHost(
      // Key = uid: ganti akun → notifikasi dimulai ulang untuk uid baru.
      key: ValueKey(uid),
      uid: uid,
      child: const HomeShell(),
    );
  }
}

/// Memulai [NotificationService] selama pengguna masuk dan menampilkan
/// notifikasi di dalam aplikasi.
class _NotificationHost extends StatefulWidget {
  const _NotificationHost({
    super.key,
    required this.uid,
    required this.child,
  });

  final String uid;
  final Widget child;

  @override
  State<_NotificationHost> createState() => _NotificationHostState();
}

class _NotificationHostState extends State<_NotificationHost> {
  NotificationService? _service;

  @override
  void initState() {
    super.initState();
    _service = context.read<NotificationService?>();
    final service = _service;
    if (service != null) {
      unawaited(
        service
            .start(uid: widget.uid, onNotification: _show)
            .catchError((Object e) => debugPrint('FCM gagal dimulai: $e')),
      );
    }
  }

  void _show(AppNotification n) {
    if (!mounted) return;
    final title = n.title ?? 'KasKu';
    final body = n.body ?? '';
    final opened = n.origin != NotificationOrigin.foreground;
    final openRecurring = n.screen == 'pengeluaran-wajib';

    // Dibuka dari notifikasi (background/terminated) dengan data
    // screen=pengeluaran-wajib → langsung ke halaman Pengeluaran wajib.
    if (opened && openRecurring) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) RecurringSummaryCard.open(context);
      });
    }

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(
          [
            opened ? 'Dibuka dari notifikasi: $title' : title,
            if (body.isNotEmpty) body,
          ].join('\n'),
        ),
        action: openRecurring && !opened
            ? SnackBarAction(
                label: 'Lihat',
                onPressed: () => RecurringSummaryCard.open(context),
              )
            : null,
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_service?.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
