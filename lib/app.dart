import 'package:dynamic_color/dynamic_color.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'pages/home_shell.dart';
import 'pages/login_page.dart';
import 'services/budget_repository.dart';
import 'services/exchange_rate_service.dart';
import 'services/recurring_expense_repository.dart';
import 'services/report_service.dart';
import 'services/transaction_repository.dart';
import 'storage/session_storage.dart';
import 'storage/settings_storage.dart';
import 'state/auth_state.dart';
import 'state/budget_state.dart';
import 'state/recurring_expense_state.dart';
import 'state/settings_state.dart';
import 'state/transaction_state.dart';
import 'theme.dart';

/// Semua Provider aplikasi, diletakkan DI ATAS [MaterialApp].
///
/// Repository dan http.Client diterima dari luar (main.dart atau test),
/// jadi implementasinya bisa diganti tanpa mengubah UI/state.
class AppProviders extends StatelessWidget {
  const AppProviders({
    super.key,
    required this.transactionRepository,
    required this.budgetRepository,
    required this.recurringExpenseRepository,
    required this.child,
    this.httpClient,
    this.startLoggedIn = false,
    this.initialMonth,
    this.settingsStorage,
    this.sessionStorage,
  });

  final TransactionRepository transactionRepository;
  final BudgetRepository budgetRepository;
  final RecurringExpenseRepository recurringExpenseRepository;
  final Widget child;

  /// Kalau null, dibuat `http.Client()` baru dan ditutup saat app dibuang.
  final http.Client? httpClient;
  final bool startLoggedIn;
  final DateTime? initialMonth;

  /// Preferensi tema & mata uang. main.dart mengisi versi shared_preferences;
  /// kalau null (test), dipakai [InMemorySettingsStorage].
  final SettingsStorage? settingsStorage;

  /// Sesi login (sementara, sebelum Firebase Auth). Kalau null (test),
  /// dipakai sesi in-memory, sehingga hanya [startLoggedIn] yang menentukan.
  final SessionStorage? sessionStorage;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // --- Service (bukan ChangeNotifier) ---
        Provider<http.Client>(
          create: (_) => httpClient ?? http.Client(),
          dispose: (_, client) {
            if (httpClient == null) client.close();
          },
        ),
        Provider<ExchangeRateService>(
          create: (ctx) => ExchangeRateService(ctx.read<http.Client>()),
        ),
        Provider<ReportService>(
          create: (ctx) => ReportService(ctx.read<http.Client>()),
        ),

        // --- State ---
        ChangeNotifierProvider<SettingsState>(
          create: (_) =>
              SettingsState(settingsStorage ?? InMemorySettingsStorage()),
        ),
        ChangeNotifierProvider<AuthState>(
          create: (_) => AuthState(
            initiallyLoggedIn: startLoggedIn,
            sessionStorage: sessionStorage,
          ),
        ),
        ChangeNotifierProvider<TransactionState>(
          create: (_) => TransactionState(
            transactionRepository,
            initialMonth: initialMonth,
          )..loadMonth(),
        ),
        // BudgetState mengikuti bulan & pengeluaran dari TransactionState.
        ChangeNotifierProvider<BudgetState>(
          create: (ctx) =>
              BudgetState(budgetRepository)..bindTo(ctx.read<TransactionState>()),
        ),
        // Pengeluaran wajib juga mengikuti bulan dari TransactionState, dan
        // membayar tagihan = menambah transaksi lewat TransactionState.
        ChangeNotifierProvider<RecurringExpenseState>(
          create: (ctx) => RecurringExpenseState(recurringExpenseRepository)
            ..bindTo(ctx.read<TransactionState>()),
        ),
      ],
      child: child,
    );
  }
}

class KasKuApp extends StatelessWidget {
  const KasKuApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode =
        context.select<SettingsState, ThemeMode>((s) => s.themeMode);
    // Material You: warna dari wallpaper (Android 12+). Di perangkat/test
    // tanpa warna dinamis, light/dark bernilai null -> fallback seed indigo.
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) => MaterialApp(
        title: 'KasKu',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(lightDynamic),
        darkTheme: AppTheme.dark(darkDynamic),
        themeMode: themeMode,
        // Aplikasi hanya berbahasa Indonesia: widget bawaan (dialog Tentang,
        // date picker, tooltip, label tombol) ikut berbahasa Indonesia apa pun
        // bahasa perangkatnya. Delegasi dari material_ui, bukan
        // flutter_localizations (yang memakai tipe dari flutter/material).
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const AuthSwitch(),
      ),
    );
  }
}

/// SEMENTARA: pilih halaman berdasarkan [AuthState.isLoggedIn].
/// Nanti diganti `AuthGate` berbasis Firebase Auth.
class AuthSwitch extends StatelessWidget {
  const AuthSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.select<AuthState, bool>((s) => s.isLoggedIn);
    return loggedIn ? const HomeShell() : const LoginPage();
  }
}
