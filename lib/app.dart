import 'package:dynamic_color/dynamic_color.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'auth_gate.dart';
import 'services/auth_service.dart';
import 'services/budget_repository.dart';
import 'services/category_repository.dart';
import 'services/cloud_transaction_service.dart';
import 'services/exchange_rate_service.dart';
import 'services/in_memory_category_repository.dart';
import 'services/notification_service.dart';
import 'services/recurring_expense_repository.dart';
import 'services/report_service.dart';
import 'services/sync_service.dart';
import 'services/syncable_document_store.dart';
import 'services/transaction_repository.dart';
import 'storage/settings_storage.dart';
import 'state/auth_state.dart';
import 'state/budget_state.dart';
import 'state/category_state.dart';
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
    this.categoryRepository,
    this.httpClient,
    this.startLoggedIn = false,
    this.initialMonth,
    this.settingsStorage,
    this.authService,
    this.cloudServiceFactory,
    this.onlineChanges,
    this.documentStore,
    this.notificationService,
  });

  final TransactionRepository transactionRepository;
  final BudgetRepository budgetRepository;
  final RecurringExpenseRepository recurringExpenseRepository;
  final Widget child;

  /// Kategori buatan pengguna. main.dart mengisi versi SQLite; kalau null
  /// (test), dipakai [InMemoryCategoryRepository].
  final CategoryRepository? categoryRepository;

  /// Kalau null, dibuat `http.Client()` baru dan ditutup saat app dibuang.
  final http.Client? httpClient;
  final bool startLoggedIn;
  final DateTime? initialMonth;

  /// Preferensi tema & mata uang. main.dart mengisi versi shared_preferences;
  /// kalau null (test), dipakai [InMemorySettingsStorage].
  final SettingsStorage? settingsStorage;

  /// Autentikasi. main.dart mengisi `FirebaseAuthService`; kalau null (test),
  /// dipakai [InMemoryAuthService] yang sudah masuk jika [startLoggedIn].
  final AuthService? authService;

  /// Membuat penyimpanan cloud (Firestore) untuk uid yang sedang masuk.
  /// main.dart mengisi versi Firestore; kalau null (test), tidak ada cloud
  /// dan `CloudTransactionService?` bernilai null.
  final CloudTransactionService Function(String uid)? cloudServiceFactory;

  /// `true` saat koneksi internet kembali (dari connectivity_plus di
  /// main.dart). Memicu sinkronisasi draft. Null di test.
  final Stream<bool>? onlineChanges;

  /// Anggaran, tagihan, dan kategori yang ikut disinkronkan. Null di test.
  final SyncableDocumentStore? documentStore;

  /// Notifikasi push (FCM). main.dart mengisi versi Firebase; null di test.
  final NotificationService? notificationService;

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
        Provider<NotificationService?>.value(value: notificationService),

        // --- State ---
        ChangeNotifierProvider<SettingsState>(
          create: (_) =>
              SettingsState(settingsStorage ?? InMemorySettingsStorage()),
        ),
        ChangeNotifierProvider<AuthState>(
          create: (_) => AuthState(
            authService ??
                InMemoryAuthService(
                  signedInAs: startLoggedIn ? InMemoryAuthService.demoUser : null,
                ),
          ),
        ),
        // Cloud mengikuti pengguna yang masuk: null saat keluar, dibuat ulang
        // kalau uid berganti.
        ProxyProvider<AuthState, CloudTransactionService?>(
          update: (_, auth, previous) {
            final uid = auth.uid;
            final factory = cloudServiceFactory;
            if (uid == null || factory == null) return null;
            return previous?.uid == uid ? previous : factory(uid);
          },
        ),
        // Akun berganti → data akun lama dikosongkan, data akun baru dimuat.
        ChangeNotifierProvider<TransactionState>(
          create: (ctx) => TransactionState(
            transactionRepository,
            initialMonth: initialMonth,
          )
            ..bindTo(ctx.read<AuthState>())
            ..loadMonth(),
        ),
        // Kategori bawaan + buatan pengguna. Mengikuti akun lewat
        // TransactionState.
        ChangeNotifierProvider<CategoryState>(
          create: (ctx) => CategoryState(
            categoryRepository ?? InMemoryCategoryRepository(),
          )..bindTo(ctx.read<TransactionState>()),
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
        // Sinkronisasi offline draft → Firestore. Aktif hanya kalau ada cloud
        // (sudah masuk) dan repository-nya SyncingTransactionRepository
        // (main.dart). lazy: false supaya langsung berjalan tanpa dibaca.
        ProxyProvider2<CloudTransactionService?, TransactionState,
            SyncController?>(
          lazy: false,
          update: (_, cloud, transactions, previous) {
            final repo = transactionRepository;
            if (cloud == null || repo is! SyncingTransactionRepository) {
              previous?.dispose();
              return null;
            }
            if (previous != null && identical(previous.cloud, cloud)) {
              return previous;
            }
            previous?.dispose();
            return SyncController(
              service: SyncService(
                repository: repo,
                cloud: cloud,
                documents: documentStore,
              ),
              repository: repo,
              transactions: transactions,
              onlineChanges: onlineChanges,
            )..start();
          },
          dispose: (_, controller) => controller?.dispose(),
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
        home: const AuthGate(),
      ),
    );
  }
}
