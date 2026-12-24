import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/services/in_memory_transaction_repository.dart';
import 'package:kasku/services/sync_service.dart';
import 'package:kasku/state/transaction_state.dart';

import '../helpers/fake_cloud_transaction_service.dart';

/// Transaksi Mei 2026. [minute] menentukan `updatedAt` (urutan pengiriman).
TransactionModel tx(
  String id, {
  int minute = 0,
  double amount = 10000,
  SyncStatus status = SyncStatus.draft,
}) =>
    TransactionModel(
      id: id,
      amount: amount,
      currency: 'IDR',
      amountIdr: amount,
      categoryId: 'makan',
      type: TransactionType.expense,
      date: DateTime(2026, 5, 3),
      syncStatus: status,
      updatedAt: DateTime(2026, 5, 3, 10, minute),
    );

void main() {
  late FakeCloudTransactionService cloud;

  setUp(() => cloud = FakeCloudTransactionService());

  // Test yang melibatkan waktu memakai testWidgets walaupun tanpa widget:
  // jamnya palsu, jadi tester.pump(15 detik) tidak benar-benar menunggu.

  group('SyncService', () {
    late InMemoryTransactionRepository repo;
    late SyncService service;

    void setUpWith(List<TransactionModel> items) {
      repo = InMemoryTransactionRepository(items);
      service = SyncService(repository: repo, cloud: cloud);
    }

    Future<List<String>> draftIds() async =>
        [for (final t in await repo.getDrafts()) t.id];

    test('draft terkirim dari yang terlama, lalu ditandai synced', () async {
      setUpWith([
        tx('baru', minute: 5),
        tx('lama', minute: 1),
        tx('sudah', status: SyncStatus.synced),
      ]);

      final result = await service.syncDrafts();

      expect(result.sent, 2);
      expect(result.failed, 0);
      expect(cloud.upsertCalls, ['lama', 'baru']);
      expect(cloud.docs['lama']!.syncStatus, SyncStatus.synced);
      expect(await draftIds(), isEmpty);
    });

    test('tidak ada draft: cloud tidak dipanggil', () async {
      setUpWith([tx('sudah', status: SyncStatus.synced)]);

      final result = await service.syncDrafts();

      expect(result.sent, 0);
      expect(cloud.upsertCalls, isEmpty);
    });

    test('satu gagal: tetap draft, yang lain terkirim, lalu dicoba lagi',
        () async {
      setUpWith([tx('a', minute: 1), tx('b', minute: 2)]);
      cloud.rejectedIds.add('a');

      final first = await service.syncDrafts();
      expect(first.sent, 1);
      expect(first.failed, 1);
      expect(cloud.docs.keys, ['b']);
      expect(await draftIds(), ['a']);

      cloud.rejectedIds.clear();
      final second = await service.syncDrafts();
      expect(second.sent, 1);
      expect(await draftIds(), isEmpty);
    });

    testWidgets('offline: timeout 15 detik, tetap draft, terkirim saat online',
        (tester) async {
      setUpWith([tx('a')]);
      cloud.offline = true;

      SyncResult? result;
      unawaited(service.syncDrafts().then((r) => result = r));
      await tester.pump(const Duration(seconds: 14));
      expect(result, isNull, reason: 'masih menunggu server');

      await tester.pump(const Duration(seconds: 1));
      expect(result!.sent, 0);
      expect(result!.failed, 1);
      expect(await draftIds(), ['a']);

      cloud.offline = false;
      expect((await service.syncDrafts()).sent, 1);
      expect(await draftIds(), isEmpty);
    });

    test('diedit saat sedang dikirim: tetap draft, editan ikut putaran lanjut',
        () async {
      setUpWith([tx('a', minute: 1, amount: 10000)]);
      cloud.gate = Completer<void>();

      final running = service.syncDrafts();
      await pumpEventQueue();
      await repo.update(tx('a', minute: 2, amount: 25000));
      cloud.gate!.complete();
      await running;

      expect(cloud.docs['a']!.amount, 10000);
      expect(await draftIds(), ['a']);

      await service.syncDrafts();
      expect(cloud.docs['a']!.amount, 25000);
      expect(await draftIds(), isEmpty);
    });

    test('dipanggil dua kali bersamaan: transaksi hanya dikirim sekali',
        () async {
      setUpWith([tx('a')]);
      cloud.gate = Completer<void>();

      final first = service.syncDrafts();
      await pumpEventQueue();
      final second = await service.syncDrafts();
      expect(second.sent, 0);

      cloud.gate!.complete();
      expect((await first).sent, 1);
      expect(cloud.upsertCalls, ['a']);
    });

    testWidgets('hapus di cloud gagal atau offline: tidak melempar error',
        (tester) async {
      setUpWith([]);
      cloud.docs['a'] = tx('a');
      cloud.rejectedIds.add('a');
      await service.deleteRemote('a');

      cloud.offline = true;
      var done = false;
      unawaited(service.deleteRemote('a').then((_) => done = true));
      await tester.pump(const Duration(seconds: 15));
      expect(done, isTrue);
    });
  });

  group('SyncController', () {
    late SyncingTransactionRepository repo;
    late TransactionState transactions;
    late StreamController<bool> online;
    late SyncController controller;

    /// Sama seperti rangkaian di AppProviders, tanpa Firebase.
    Future<void> startWith(List<TransactionModel> items) async {
      repo = SyncingTransactionRepository(InMemoryTransactionRepository(items));
      transactions = TransactionState(repo, initialMonth: DateTime(2026, 5));
      await transactions.loadMonth();
      online = StreamController<bool>.broadcast();
      controller = SyncController(
        service: SyncService(repository: repo, cloud: cloud),
        repository: repo,
        transactions: transactions,
        onlineChanges: online.stream,
      )..start();
    }

    void stop() {
      controller.dispose();
      transactions.dispose();
      unawaited(online.close());
    }

    /// Lewati debounce 1 detik dan biarkan putaran sinkron selesai.
    Future<void> passDebounce(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }

    testWidgets('saat dimulai: draft lama terkirim, status di UI ikut berubah',
        (tester) async {
      await startWith([tx('a')]);
      expect(transactions.findById('a')!.syncStatus, SyncStatus.draft);

      await passDebounce(tester);

      expect(cloud.docs.keys, ['a']);
      expect(transactions.findById('a')!.syncStatus, SyncStatus.synced);
      stop();
    });

    testWidgets('transaksi ditambah lalu diedit: terkirim otomatis',
        (tester) async {
      await startWith([]);
      await passDebounce(tester);

      await transactions.add(tx('a', amount: 10000));
      await passDebounce(tester);
      expect(cloud.docs['a']!.amount, 10000);

      await transactions.update(tx('a', amount: 25000));
      expect(transactions.findById('a')!.syncStatus, SyncStatus.draft);
      await passDebounce(tester);
      expect(cloud.docs['a']!.amount, 25000);
      expect(transactions.findById('a')!.syncStatus, SyncStatus.synced);
      stop();
    });

    testWidgets('perubahan beruntun menunggu debounce 1 detik terakhir',
        (tester) async {
      await startWith([]);
      await passDebounce(tester);

      await transactions.add(tx('a', minute: 1));
      await tester.pump(const Duration(milliseconds: 600));
      await transactions.add(tx('b', minute: 2));
      await tester.pump(const Duration(milliseconds: 600));
      expect(cloud.upsertCalls, isEmpty);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(cloud.upsertCalls, ['a', 'b']);
      stop();
    });

    testWidgets('offline → online: draft terkirim saat koneksi kembali',
        (tester) async {
      cloud.offline = true;
      await startWith([]);
      await transactions.add(tx('a'));
      await passDebounce(tester);
      // Putaran 1 gagal: kirim draft timeout, lalu ambil data cloud timeout.
      await tester.pump(const Duration(seconds: 15));
      await tester.pump(const Duration(seconds: 15));
      expect(cloud.docs, isEmpty);

      // Koneksi putus (false) tidak memicu pengiriman.
      online.add(false);
      await passDebounce(tester);
      expect(cloud.upsertCalls, ['a']);

      cloud.offline = false;
      online.add(true);
      await passDebounce(tester);
      expect(cloud.docs.keys, ['a']);
      expect(transactions.findById('a')!.syncStatus, SyncStatus.synced);
      stop();
    });

    testWidgets('online saat putaran lama masih berjalan: draft baru ikut',
        (tester) async {
      await startWith([]);
      await passDebounce(tester);

      // A sedang menunggu server, lalu B ditambah dan koneksi kembali.
      cloud.gate = Completer<void>();
      await transactions.add(tx('a', minute: 1));
      await tester.pump(const Duration(seconds: 5));
      await transactions.add(tx('b', minute: 2));
      online.add(true);
      await tester.pump(const Duration(seconds: 2));
      expect(cloud.upsertCalls, ['a']);

      cloud.gate!.complete(); // server menerima A
      await tester.pump();
      await passDebounce(tester);

      expect(cloud.upsertCalls, ['a', 'b']);
      expect(transactions.findById('b')!.syncStatus, SyncStatus.synced);

      // Cukup satu putaran susulan, tidak berulang terus.
      await tester.pump(const Duration(minutes: 1));
      expect(cloud.upsertCalls, ['a', 'b']);
      stop();
    });

    testWidgets('gagal terus: dicoba lagi sendiri, jedanya makin panjang',
        (tester) async {
      cloud.offline = true;
      await startWith([tx('a')]);

      Future<void> wait(int seconds) async {
        for (var i = 0; i < seconds; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
      }

      // Satu putaran gagal = 30 detik (kirim + ambil data, masing-masing
      // timeout 15 detik). Jeda sesudahnya 30, 60, 120, 240, lalu tetap 300.
      await wait(600);
      expect(cloud.upsertCalls.length, 5);
      await wait(660);
      expect(cloud.upsertCalls.length, 7);
      expect(transactions.findById('a')!.syncStatus, SyncStatus.draft);

      // Server bisa dihubungi lagi tanpa pemicu apa pun (tidak ada event
      // koneksi, tidak ada tombol): tetap terkirim.
      cloud.offline = false;
      await wait(331);
      expect(transactions.findById('a')!.syncStatus, SyncStatus.synced);
      stop();
    });

    testWidgets('pasang ulang: transaksi dari cloud muncul lagi',
        (tester) async {
      cloud.docs['a'] = tx('a', amount: 10000);
      cloud.docs['b'] = tx('b', amount: 25000);
      await startWith([]); // database HP kosong
      expect(transactions.items, isEmpty);

      await passDebounce(tester);
      expect(transactions.items.map((t) => t.id), unorderedEquals(['a', 'b']));
      expect(transactions.totalExpense, 35000);
      expect(transactions.findById('a')!.syncStatus, SyncStatus.synced);
      expect(cloud.upsertCalls, isEmpty); // tidak dikirim balik

      // Cukup sekali per login, tidak diunduh lagi di setiap perubahan.
      await transactions.add(tx('c'));
      await passDebounce(tester);
      expect(cloud.fetchCalls, 1);
      stop();
    });

    testWidgets('pasang ulang saat jaringan bermasalah: dipulihkan belakangan',
        (tester) async {
      cloud.docs['a'] = tx('a');
      cloud.offline = true;
      await startWith([]);
      await passDebounce(tester);
      await tester.pump(const Duration(seconds: 15)); // ambil data timeout
      expect(transactions.items, isEmpty);

      cloud.offline = false;
      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(transactions.items.single.id, 'a');
      stop();
    });

    testWidgets('keluar akun di tengah putaran: tidak ada putaran susulan',
        (tester) async {
      await startWith([]);
      await passDebounce(tester);
      cloud.gate = Completer<void>();
      await transactions.add(tx('a', minute: 1));
      await passDebounce(tester);
      await transactions.add(tx('b', minute: 2));
      await passDebounce(tester);

      controller.dispose();
      cloud.gate!.complete();
      await tester.pump(const Duration(minutes: 1));

      expect(cloud.upsertCalls, ['a']);
      transactions.dispose();
      unawaited(online.close());
    });

    testWidgets('transaksi dihapus: ikut terhapus di cloud', (tester) async {
      await startWith([tx('a'), tx('b')]);
      await passDebounce(tester);
      expect(cloud.docs.keys, unorderedEquals(['a', 'b']));

      await transactions.delete('a');
      await tester.pump();
      expect(cloud.docs.keys, ['b']);
      stop();
    });

    testWidgets('setelah dispose (keluar akun): tidak mengirim lagi',
        (tester) async {
      await startWith([tx('a')]);
      controller.dispose(); // sebelum debounce habis

      await transactions.add(tx('b'));
      online.add(true);
      await passDebounce(tester);

      expect(cloud.upsertCalls, isEmpty);
      expect((await controller.syncNow()).sent, 0);
      expect(repo.onChanged, isNull);
      expect(repo.onDeleted, isNull);
      transactions.dispose();
      unawaited(online.close());
    });
  });
}
