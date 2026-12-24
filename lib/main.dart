import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'services/firebase_auth_service.dart';
import 'services/firebase_notification_service.dart';
import 'services/firestore_transaction_service.dart';
import 'services/sync_service.dart';
import 'storage/account_databases.dart';
import 'storage/shared_prefs_settings_storage.dart';
import 'storage/sqlite_budget_repository.dart';
import 'storage/sqlite_category_repository.dart';
import 'storage/sqlite_document_store.dart';
import 'storage/sqlite_recurring_expense_repository.dart';
import 'storage/sqlite_transaction_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase project `nasikepal-kasku` (dibuat dengan `flutterfire configure`).
  // Hanya dipanggil di sini: test membangun aplikasi lewat AppProviders tanpa
  // Firebase, jadi tidak bergantung pada plugin native.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Notifikasi FCM saat aplikasi di background/terminated (fungsi top-level).
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  // Nama bulan/hari dalam Bahasa Indonesia untuk DateFormat.
  await initializeDateFormatting('id_ID');
  Intl.defaultLocale = 'id_ID';

  // Preferensi (tema, mata uang default) dibaca sebelum runApp: tema
  // tersimpan langsung dipakai di frame pertama. Sesi login disimpan Firebase
  // Auth sendiri (lihat AuthGate).
  final settingsStorage = await SharedPrefsSettingsStorage.create();

  final authService =
      FirebaseAuthService(FirebaseAuth.instance, GoogleSignIn.instance);

  // Data tersimpan permanen di SQLite, satu file per akun. Satu-satunya
  // tempat repository dipilih: UI dan state hanya mengenal interface-nya. Test
  // memakai fake/in-memory lewat AppProviders.
  final databases =
      AccountDatabases(currentUid: () => authService.currentUser?.uid);
  // Dibungkus supaya perubahan lokal memicu sinkronisasi ke Firestore.
  final transactionRepo =
      SyncingTransactionRepository(SqliteTransactionRepository(databases.current));
  // Antrean anggaran, tagihan, dan kategori yang dikirim ke Firestore.
  final documents = SqliteDocumentStore(databases.current);
  final budgetRepo = SqliteBudgetRepository(
    databases.current,
    onChanged: documents.notifyChanged,
  );
  final categoryRepo = SqliteCategoryRepository(
    databases.current,
    onChanged: documents.notifyChanged,
  );
  final recurringRepo = SqliteRecurringExpenseRepository(
    databases.current,
    onChanged: documents.notifyChanged,
  );

  runApp(
    AppProviders(
      transactionRepository: transactionRepo,
      budgetRepository: budgetRepo,
      recurringExpenseRepository: recurringRepo,
      categoryRepository: categoryRepo,
      settingsStorage: settingsStorage,
      authService: authService,
      documentStore: documents,
      cloudServiceFactory: (uid) =>
          FirestoreTransactionService(FirebaseFirestore.instance, uid),
      onlineChanges: Connectivity().onConnectivityChanged
          .map((results) => !results.contains(ConnectivityResult.none))
          .asBroadcastStream(),
      notificationService: FirebaseNotificationService(
        FirebaseMessaging.instance,
        FirebaseFirestore.instance,
      ),
      child: const KasKuApp(),
    ),
  );
}
