import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'pages/home_shell.dart';
import 'pages/login_page.dart';
import 'state/auth_state.dart';

/// Gerbang autentikasi: menampilkan Login atau Beranda sesuai sesi.
///
/// [AuthState] mendengarkan `authStateChanges()` Firebase, jadi:
/// - sesi yang tersimpan langsung dipakai saat aplikasi dibuka ulang,
/// - setelah masuk/daftar, Beranda tampil otomatis,
/// - setelah Keluar, Login tampil otomatis.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final initializing =
        context.select<AuthState, bool>((s) => s.isInitializing);
    final loggedIn = context.select<AuthState, bool>((s) => s.isLoggedIn);

    if (initializing) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return loggedIn ? const HomeShell() : const LoginPage();
  }
}
