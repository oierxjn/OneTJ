import 'package:onetj/app/session/session_controller.dart';
import 'package:onetj/services/tongji.dart';

import 'package:onetj/models/course_schedule_data.dart';
import 'package:onetj/repo/course_schedule_repository.dart';
import 'package:onetj/models/school_calendar_data.dart';
import 'package:onetj/repo/school_calendar_repository.dart';
import 'package:onetj/services/timetable_index_builder.dart';
import 'package:onetj/services/term_key_resolver.dart';
import 'package:onetj/models/timetable_index.dart';

/// 课表页所需的取数与周数能力，便于视图模型注入测试替身。
abstract interface class TimetableDataSource {
  /// 当前周数；当前会话下没有可展示的周数时返回 null。
  Future<int?> getSchoolCalendarCurrentWeek();

  /// 课表索引；当前会话下没有可展示的课表时返回 null。
  Future<TimetableIndex?> getTimetableIndex();

  /// 强制联网刷新；失败抛异常，不回退缓存。
  Future<TimetableIndex> refreshTimetableIndex();

  /// 课表缓存的上次更新时间；只读本地，不联网。
  Future<DateTime?> getLastFetchedAt();
}

/// 课表取数编排。
///
/// 按会话选择取数通路：已登录按 TTL 走缓存或联网；失效态只读缓存并忽略
/// TTL，但仍校验学期一致；游客/unknown 不读缓存，返回 null。
///
/// 返回 null 表示「当前会话下没有可展示的数据」，真正的取数失败仍抛异常，
/// 由调用方分类处理。
class TimetableDataService implements TimetableDataSource {
  TimetableDataService({
    required TongjiApi api,
    required CourseScheduleRepository scheduleRepository,
    required SchoolCalendarRepository calendarRepository,
    required TermKeyResolver termKeyResolver,
    required SessionController sessionController,
    TimetableIndexBuilder indexBuilder = const TimetableIndexBuilder(),
  })  : _api = api,
        _indexBuilder = indexBuilder,
        _scheduleRepository = scheduleRepository,
        _calendarRepository = calendarRepository,
        _termKeyResolver = termKeyResolver,
        _sessionController = sessionController;

  final TongjiApi _api;
  final TimetableIndexBuilder _indexBuilder;
  final CourseScheduleRepository _scheduleRepository;
  final SchoolCalendarRepository _calendarRepository;
  final TermKeyResolver _termKeyResolver;
  final SessionController _sessionController;

  bool get _canGoOnline => _sessionController.isAuthenticated;

  bool get _isExpired => _sessionController.status == AuthStatus.expired;

  /// 获取当前周数。
  ///
  /// 已登录按 TTL 取数；失效态只读校历缓存、忽略 TTL；游客/unknown 不读
  /// 缓存，返回 null。
  @override
  Future<int?> getSchoolCalendarCurrentWeek() async {
    if (!_canGoOnline) {
      if (!_isExpired) {
        return null;
      }
      await _calendarRepository.ensureLoaded();
      return _calendarRepository.cachedData?.week;
    }
    final SchoolCalendarData data = await _calendarRepository.getOrFetch(
      now: DateTime.now(),
      fetcher: _api.fetchSchoolCalendarCurrentTerm,
    );
    return data.week;
  }

  /// 获取课表索引。
  ///
  /// 已登录按 TTL 取数；失效态只读课表缓存、忽略 TTL；游客/unknown 不读
  /// 缓存，返回 null。
  @override
  Future<TimetableIndex?> getTimetableIndex() async {
    if (!_canGoOnline) {
      if (!_isExpired) {
        return null;
      }
      return _readCachedTimetableIndex();
    }
    final DateTime now = DateTime.now();
    final String? termKey = await _termKeyResolver.resolveCurrentTermKey(
      now: now,
      fetchSchoolCalendar: _api.fetchSchoolCalendarCurrentTerm,
    );
    final CourseScheduleData data = await _scheduleRepository.getOrFetch(
      now: now,
      termKey: termKey,
      fetcher: _api.fetchStudentTimetable,
    );
    return _indexBuilder.buildIndex(data);
  }

  /// 失效态只读缓存：忽略 TTL，但仍要求课表缓存学期与校历缓存一致。
  ///
  /// TTL 放宽的是「多久没更新」，不是「哪个学期」：跨学期展示会把上一学期
  /// 的课表当成当前学期，因此学期未知或与缓存校历不符时宁可不展示。
  Future<TimetableIndex?> _readCachedTimetableIndex() async {
    await _scheduleRepository.ensureLoaded();
    final CourseScheduleData? data = _scheduleRepository.cachedData;
    final CourseScheduleCacheMeta? meta = _scheduleRepository.cachedMeta;
    if (data == null || meta == null) {
      return null;
    }
    final String? termKey =
        await _termKeyResolver.resolveCurrentTermKeyFromCache();
    if (termKey == null || meta.termKey != termKey) {
      return null;
    }
    return _indexBuilder.buildIndex(data);
  }

  /// 强制刷新课表索引
  ///
  /// 绕过缓存 TTL 直接从服务器拉取课表，成功后写回缓存。
  /// 学期标识仍由 [TermKeyResolver] 解析，换学期时缓存自动失效。
  @override
  Future<TimetableIndex> refreshTimetableIndex() async {
    final DateTime now = DateTime.now();
    final String? termKey = await _termKeyResolver.resolveCurrentTermKey(
      now: now,
      fetchSchoolCalendar: _api.fetchSchoolCalendarCurrentTerm,
    );
    final CourseScheduleData data = await _scheduleRepository.refresh(
      now: now,
      termKey: termKey,
      fetcher: _api.fetchStudentTimetable,
    );
    return _indexBuilder.buildIndex(data);
  }

  @override
  Future<DateTime?> getLastFetchedAt() async {
    await _scheduleRepository.ensureLoaded();
    final CourseScheduleCacheMeta? meta = _scheduleRepository.cachedMeta;
    if (meta == null || meta.lastFetchedAtMillis <= 0) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch(meta.lastFetchedAtMillis)
        .toLocal();
  }
}
