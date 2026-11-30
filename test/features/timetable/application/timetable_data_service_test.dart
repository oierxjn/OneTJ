import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:onetj/app/session/session_controller.dart';
import 'package:onetj/features/timetable/application/timetable_data_service.dart';
import 'package:onetj/models/course_schedule_data.dart';
import 'package:onetj/models/school_calendar_data.dart';
import 'package:onetj/models/token_data.dart';
import 'package:onetj/repo/course_schedule_repository.dart';
import 'package:onetj/repo/school_calendar_repository.dart';
import 'package:onetj/repo/token_repository.dart';
import 'package:onetj/services/auth_token_provider.dart';
import 'package:onetj/services/term_key_resolver.dart';
import 'package:onetj/services/tongji.dart';

const String _termKey = '2026-1';

TokenData _validToken() {
  return TokenData(
    accessToken: 'access-token',
    refreshToken: 'refresh-token',
    tokenType: 'Bearer',
    scope: 'scope',
    idToken: 'id-token',
    sessionState: 'session-state',
    accessTokenExpiresIn: 3600,
    refreshTokenExpiresIn: 7200,
    issuedAt: DateTime.now(),
  );
}

SchoolCalendarData _calendarData({int week = 2}) {
  return SchoolCalendarData(
    schoolCalendar: SchoolCalendarItemData(
      id: 1,
      year: 2026,
      term: 1,
      beginDay: 1789468800000,
      endDay: 1796035200000,
      weekNum: 16,
      weekBeginDay: 2,
      createdAt: null,
      updatedAt: null,
      deleteFlag: null,
    ),
    week: week,
    simpleName: '26-27秋',
    now: '2026年9月',
    name: '2026-2027学年秋季学期',
  );
}

class _Harness {
  _Harness({
    required this.service,
    required this.session,
    required this.requests,
    required this.calendarStorage,
    required this.scheduleStorage,
  });

  final TimetableDataService service;
  final SessionController session;
  final List<Uri> requests;
  final InMemorySchoolCalendarStorage calendarStorage;
  final InMemoryCourseScheduleStorage scheduleStorage;
}

Future<_Harness> _buildHarness({
  required AuthStatus status,
  bool allowNetwork = false,
}) async {
  final SessionController session = SessionController();
  if (status != AuthStatus.unknown) {
    session.completeBoot(status);
  }
  final TokenRepository tokenRepository =
      TokenRepository(storage: InMemoryTokenStorage());
  await tokenRepository.saveToken(_validToken());

  final List<Uri> requests = <Uri>[];
  Future<http.Response> handleNetwork(Uri uri) async {
    requests.add(uri);
    if (!allowNetwork) {
      fail('当前会话不应发起网络请求: $uri');
    }
    return http.Response('{"message":"boom"}', 500);
  }

  final InMemorySchoolCalendarStorage calendarStorage =
      InMemorySchoolCalendarStorage();
  final InMemoryCourseScheduleStorage scheduleStorage =
      InMemoryCourseScheduleStorage();
  final SchoolCalendarRepository calendarRepository =
      SchoolCalendarRepository(storage: calendarStorage);
  final CourseScheduleRepository scheduleRepository =
      CourseScheduleRepository(storage: scheduleStorage);
  final TongjiApi api = TongjiApi(
    auth: AuthTokenProvider(
      repository: tokenRepository,
      httpPost: (
        Uri uri, {
        Map<String, String>? headers,
        Object? body,
        Encoding? encoding,
        String loggerName = 'Http',
      }) =>
          handleNetwork(uri),
    ),
    sessionController: session,
    httpGet: (
      Uri uri, {
      Map<String, String>? headers,
      String loggerName = 'Http',
    }) =>
        handleNetwork(uri),
    httpPost: (
      Uri uri, {
      Map<String, String>? headers,
      Object? body,
      Encoding? encoding,
      String loggerName = 'Http',
    }) =>
        handleNetwork(uri),
  );

  return _Harness(
    service: TimetableDataService(
      api: api,
      scheduleRepository: scheduleRepository,
      calendarRepository: calendarRepository,
      termKeyResolver: TermKeyResolver(
        calendarRepository: calendarRepository,
        scheduleRepository: scheduleRepository,
      ),
      sessionController: session,
    ),
    session: session,
    requests: requests,
    calendarStorage: calendarStorage,
    scheduleStorage: scheduleStorage,
  );
}

/// 预置 30 天前的校历/课表缓存：TTL 早已过期，只剩“缓存是否展示”这一个变量。
Future<CourseScheduleData> _seedStaleCache(
  _Harness harness, {
  String termKey = _termKey,
  bool withCalendar = true,
}) async {
  final int staleMillis =
      DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch;
  if (withCalendar) {
    await harness.calendarStorage.save(_calendarData());
    await harness.calendarStorage.saveMeta(
      SchoolCalendarCacheMeta(lastFetchedAtMillis: staleMillis),
    );
  }
  const CourseScheduleData schedule =
      CourseScheduleData(items: <CourseScheduleItemData>[]);
  await harness.scheduleStorage.save(schedule);
  await harness.scheduleStorage.saveMeta(
    CourseScheduleCacheMeta(
      lastFetchedAtMillis: staleMillis,
      termKey: termKey,
    ),
  );
  return schedule;
}

void main() {
  group('TimetableDataService 失效态只读缓存（忽略 TTL）', () {
    test('缓存已过期 30 天仍然展示，且全程不联网', () async {
      final _Harness harness = await _buildHarness(status: AuthStatus.expired);
      final CourseScheduleData schedule = await _seedStaleCache(harness);

      expect(await harness.service.getSchoolCalendarCurrentWeek(), 2);
      final index = await harness.service.getTimetableIndex();
      expect(index, isNotNull);
      expect(identical(index!.sourceData, schedule), isTrue);
      expect(harness.requests, isEmpty);
    });

    test('无缓存时返回 null，不回退联网', () async {
      final _Harness harness = await _buildHarness(status: AuthStatus.expired);

      expect(await harness.service.getSchoolCalendarCurrentWeek(), isNull);
      expect(await harness.service.getTimetableIndex(), isNull);
      expect(harness.requests, isEmpty);
    });

    test('课表缓存学期与校历缓存不一致时返回 null', () async {
      final _Harness harness = await _buildHarness(status: AuthStatus.expired);
      await _seedStaleCache(harness, termKey: '2025-2');

      expect(await harness.service.getTimetableIndex(), isNull);
      expect(harness.requests, isEmpty);
    });

    test('校历缓存缺失时学期未知，不展示课表', () async {
      final _Harness harness = await _buildHarness(status: AuthStatus.expired);
      await _seedStaleCache(harness, withCalendar: false);

      expect(await harness.service.getSchoolCalendarCurrentWeek(), isNull);
      expect(await harness.service.getTimetableIndex(), isNull);
      expect(harness.requests, isEmpty);
    });
  });

  group('TimetableDataService 其他会话不受影响', () {
    test('游客态即使有缓存也返回 null', () async {
      final _Harness harness = await _buildHarness(status: AuthStatus.guest);
      await _seedStaleCache(harness);

      expect(await harness.service.getSchoolCalendarCurrentWeek(), isNull);
      expect(await harness.service.getTimetableIndex(), isNull);
      expect(harness.requests, isEmpty);
    });

    test('已登录且缓存过期时照常联网', () async {
      final _Harness harness = await _buildHarness(
        status: AuthStatus.authenticated,
        allowNetwork: true,
      );
      await _seedStaleCache(harness);

      await expectLater(
        harness.service.getTimetableIndex(),
        throwsA(anything),
      );
      expect(harness.requests, isNotEmpty);
    });
  });
}
