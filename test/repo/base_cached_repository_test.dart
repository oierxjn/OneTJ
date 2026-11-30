import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:onetj/app/logging/log_entry.dart';
import 'package:onetj/app/logging/logger.dart';
import 'package:onetj/models/student_info_data.dart';
import 'package:onetj/repo/student_info_repository.dart';

import 'student_info_fixtures.dart';

/// 可控时序与可控失败的存储替身。
///
/// [gate] 非空时 save/saveMeta 在生效前挂起，用来把「某个存储操作尚在飞」这段
/// 窗口做成确定性的；[failNext] 模拟一次磁盘写失败。两者都是为了让
/// `BaseNetCachedRepository` 的持久化队列行为可断言：真实 Hive 的时序不可控，
/// 而 `InMemoryStudentInfoStorage` 的方法体在一个微任务内完成，会系统性低估
/// 交错的窗口。
class _Storage implements StudentInfoStorage {
  StudentInfoData? data;
  StudentInfoCacheMeta? meta;

  /// 每次 save/saveMeta 的起止事件，用于断言写入是否真的串行。
  final List<String> log = <String>[];
  int _sequence = 0;
  Completer<void>? gate;
  Completer<void>? readGate;
  bool failNext = false;
  int readCount = 0;
  int metaReadCount = 0;

  @override
  Future<StudentInfoData?> read() async {
    readCount += 1;
    if (readGate != null) {
      await readGate!.future;
    }
    return data;
  }

  @override
  Future<StudentInfoCacheMeta?> readMeta() async {
    metaReadCount += 1;
    if (readGate != null) {
      await readGate!.future;
    }
    return meta;
  }

  @override
  Future<void> save(StudentInfoData value) async {
    final int id = ++_sequence;
    log.add('save#$id 开始');
    if (gate != null) {
      await gate!.future;
    }
    if (failNext) {
      failNext = false;
      log.add('save#$id 失败');
      throw Exception('simulated disk failure');
    }
    log.add('save#$id 完成');
    data = value;
  }

  @override
  Future<void> saveMeta(StudentInfoCacheMeta value) async {
    if (gate != null) {
      await gate!.future;
    }
    meta = value;
  }

  @override
  Future<void> clear() async {
    data = null;
    meta = null;
  }
}

void main() {
  group('BaseNetCachedRepository 持久化队列', () {
    test('两次写入串行：后一次在前一次完成之后才开始', () async {
      final _Storage storage = _Storage()..gate = Completer<void>();
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      final Future<StudentInfoData> first = repository.getOrFetch(
        now: DateTime(2026, 1, 1),
        fetcher: () async => buildStudentInfo(),
      );
      await Future<void>.delayed(Duration.zero);

      final Future<StudentInfoData> second = repository.refresh(
        now: DateTime(2026, 1, 2),
        fetcher: () async => buildStudentInfo(),
      );
      await Future<void>.delayed(Duration.zero);

      // 第一次写入仍挂在 gate 上，此时第二次不得已经开始。
      expect(storage.log, <String>['save#1 开始'],
          reason: '串行意味着前一次未完成前，后一次不得启动');

      storage.gate!.complete();
      await first;
      await second;
    });

    test('一次写失败后，后续写入仍能落盘', () async {
      final _Storage storage = _Storage()..failNext = true;
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      // 第一次写入失败：getOrFetch 本身仍返回数据（内存已缓存），故不 await 队列。
      await repository.getOrFetch(
        now: DateTime(2026, 1, 1),
        fetcher: () async => buildStudentInfo(),
      );
      await Future<void>.delayed(Duration.zero);

      await repository.refresh(
        now: DateTime(2026, 1, 2),
        fetcher: () async => buildStudentInfo(deptName: 'After Failure'),
      );

      // getOrFetch / refresh 只等 fetch，不等落盘（持久化是 fire-and-forget），
      // 故显式 flush 后再断言存储内容。
      await repository.flush();
      expect(storage.data?.deptName, 'After Failure',
          reason: '单次磁盘写失败不得堵死后续写入');
    });

    test('一次写失败后 clearCache 仍成功', () async {
      final _Storage storage = _Storage()..failNext = true;
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      await repository.getOrFetch(
        now: DateTime(2026, 1, 1),
        fetcher: () async => buildStudentInfo(),
      );
      await Future<void>.delayed(Duration.zero);

      // 登出编排串行 await 各仓库的 clearCache，任一抛异常都会中断其后所有
      // 仓库的清理，并把会话留在半登出状态。
      await expectLater(repository.clearCache(), completes);

      expect(storage.data, isNull);
      expect(storage.meta, isNull);
    });

    test('写失败后连续 clearCache 仍成功（登出编排的串行清理）', () async {
      final _Storage first = _Storage()..failNext = true;
      final _Storage second = _Storage();
      final StudentInfoRepository repositoryA =
          StudentInfoRepository(storage: first);
      final StudentInfoRepository repositoryB =
          StudentInfoRepository(storage: second);

      await repositoryA.getOrFetch(
        now: DateTime(2026, 1, 1),
        fetcher: () async => buildStudentInfo(),
      );
      await Future<void>.delayed(Duration.zero);

      // 模拟 LogoutService.clearSession 的形状：串行 await 多个仓库的 clearCache，
      // 前序仓库有过写失败。任一抛出都会让后续仓库不被清理。
      final List<String> results = <String>[];
      for (final StudentInfoRepository repo in <StudentInfoRepository>[
        repositoryA,
        repositoryB,
      ]) {
        try {
          await repo.clearCache();
          results.add('ok');
        } catch (_) {
          results.add('FAIL');
        }
      }

      expect(results, <String>['ok', 'ok'],
          reason: '前序仓库的写失败不得中断后续仓库的清理');
    });

    test('写失败记入日志，且不影响 getData 结果', () async {
      final _Storage storage = _Storage()..failNext = true;
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      final StudentInfoData data = await repository.getOrFetch(
        now: DateTime(2026, 1, 1),
        fetcher: () async => buildStudentInfo(),
      );

      // 单次写盘失败不打断主流程：调用方照常拿到数据。
      expect(data.deptName, 'Computer Science');

      await repository.flush();
      await Future<void>.delayed(Duration.zero);

      final List<AppLogEntry> entries = AppLogger.recent(limit: 100);
      expect(
        entries.where(
          (AppLogEntry entry) =>
              entry.loggerName == 'StudentInfoRepository' &&
              entry.message == 'Cache persist failed, memory cache only',
        ),
        isNotEmpty,
        reason: '队列无人 await，_saveCache 是错误唯一的落脚点，必须留下记录',
      );
    });

    test('flush 等待在飞的写入', () async {
      final _Storage storage = _Storage()..gate = Completer<void>();
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      await repository.getOrFetch(
        now: DateTime(2026, 1, 1),
        fetcher: () async => buildStudentInfo(),
      );
      await Future<void>.delayed(Duration.zero);

      Future<bool> flushed = repository.flush().then((_) => true);
      await Future<void>.delayed(Duration.zero);
      expect(await flushed.timeout(const Duration(milliseconds: 50),
          onTimeout: () => false), isFalse,
          reason: '写入尚在飞时 flush 不应返回');

      storage.gate!.complete();
      await repository.flush().timeout(const Duration(seconds: 1));
      // 走到这里说明在飞的写入已被等到。
    });
  });

  group('BaseNetCachedRepository 加载', () {
    test('ensureLoaded 只读一次存储', () async {
      final _Storage storage = _Storage()..data = buildStudentInfo();
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      await repository.ensureLoaded();
      await repository.ensureLoaded();

      expect(storage.readCount, 1);
      expect(storage.metaReadCount, 1);
    });

    test('getCached 只读内存，不触发加载', () async {
      final _Storage storage = _Storage()..data = buildStudentInfo();
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      expect(await repository.getCached(), isNull, reason: '未加载时不应读盘');
      expect(storage.readCount, 0);

      await repository.ensureLoaded();
      expect((await repository.getCached())?.deptName, 'Computer Science');
      expect(storage.readCount, 1);
    });

    test('clearCache 等待在飞加载，旧数据不回填', () async {
      final _Storage storage = _Storage()
        ..data = buildStudentInfo(deptName: 'Old')
        ..readGate = Completer<void>();
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      final Future<void> loading = repository.ensureLoaded();
      await Future<void>.delayed(Duration.zero);
      expect(storage.readCount, 1);

      bool cleared = false;
      final Future<void> clearing = repository.clearCache();
      unawaited(clearing.whenComplete(() => cleared = true));

      await Future<void>.delayed(Duration.zero);
      expect(cleared, isFalse, reason: '清理应等待在飞的加载');

      storage.readGate!.complete();
      await loading.catchError((Object _) {});
      await clearing;

      expect(await repository.getCached(), isNull);
      expect(storage.data, isNull);
    });

    test('并发 ensureLoaded 共享同一次读盘', () async {
      final _Storage storage = _Storage()
        ..data = buildStudentInfo()
        ..readGate = Completer<void>();
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      final Future<void> first = repository.ensureLoaded();
      final Future<void> second = repository.ensureLoaded();
      await Future<void>.delayed(Duration.zero);

      expect(storage.readCount, 1, reason: '第二次调用应加入在飞加载');
      expect(storage.metaReadCount, 0, reason: 'data 读尚未完成，meta 还未开始');

      storage.readGate!.complete();
      await Future.wait(<Future<void>>[first, second]);

      expect(storage.readCount, 1);
      expect(storage.metaReadCount, 1);
    });

    test('clearCache 后 ensureLoaded 重新读盘', () async {
      final _Storage storage = _Storage()..data = buildStudentInfo();
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      await repository.ensureLoaded();
      expect(storage.readCount, 1);

      await repository.clearCache();
      await repository.ensureLoaded();

      expect(storage.readCount, 2);
      expect(storage.metaReadCount, 2);
    });

    test('getOrFetch 不需要手动预热', () async {
      final _Storage storage = _Storage()
        ..data = buildStudentInfo(deptName: 'Stored Dept')
        ..meta = StudentInfoCacheMeta(
          lastFetchedAtMillis: DateTime(2026, 1, 1).millisecondsSinceEpoch,
        );
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      final StudentInfoData data = await repository.getOrFetch(
        now: DateTime(2026, 1, 1, 12),
        fetcher: () async => throw StateError('不应联网'),
      );

      expect(data.deptName, 'Stored Dept');
      expect(storage.readCount, 1);
    });

    test('refresh 后 ensureLoaded 不覆盖内存新值', () async {
      final _Storage storage = _Storage()
        ..data = buildStudentInfo(deptName: 'Old')
        ..meta = StudentInfoCacheMeta(
          lastFetchedAtMillis: DateTime(2026, 1, 1).millisecondsSinceEpoch,
        );
      final StudentInfoRepository repository =
          StudentInfoRepository(storage: storage);

      await repository.refresh(
        now: DateTime(2026, 1, 2),
        fetcher: () async => buildStudentInfo(deptName: 'New'),
      );
      await repository.flush();

      await repository.ensureLoaded();

      expect((await repository.getCached())?.deptName, 'New');
      expect(storage.readCount, 0, reason: 'refresh 已把内存标记为权威，不应再读盘');
    });
  });
}
