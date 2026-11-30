import 'package:onetj/app/logging/logger.dart';
import 'package:onetj/repo/course_schedule_repository.dart';
import 'package:onetj/models/school_calendar_data.dart';
import 'package:onetj/repo/school_calendar_repository.dart';

class TermKeyResolver {
  TermKeyResolver({
    required SchoolCalendarRepository calendarRepository,
    required CourseScheduleRepository scheduleRepository,
  })  : _calendarRepository = calendarRepository,
        _scheduleRepository = scheduleRepository;

  final SchoolCalendarRepository _calendarRepository;
  final CourseScheduleRepository _scheduleRepository;

  Future<String?> resolveCurrentTermKey({
    required DateTime now,
    required Future<SchoolCalendarData> Function() fetchSchoolCalendar,
  }) async {
    try {
      final SchoolCalendarData calendar = await _calendarRepository.getOrFetch(
        now: now,
        fetcher: fetchSchoolCalendar,
      );
      return formatTermKey(calendar);
    } catch (error, stackTrace) {
      await _scheduleRepository.ensureLoaded();
      final CourseScheduleCacheMeta? meta =
          await _scheduleRepository.getCachedMeta();
      AppLogger.warning(
        'Term key from school calendar failed, fell back to schedule cache meta',
        loggerName: 'TermKeyResolver',
        error: error,
        stackTrace: stackTrace,
        context: <String, Object?>{
          'fallbackTermKey': meta?.termKey,
        },
      );
      return meta?.termKey;
    }
  }

  /// 只读缓存解析当前学期 key。
  ///
  /// 唯一来源是校历缓存。
  /// 由调用方决定是否展示课表。
  Future<String?> resolveCurrentTermKeyFromCache() async {
    await _calendarRepository.ensureLoaded();
    final SchoolCalendarData? calendar =
        await _calendarRepository.getCached();
    if (calendar == null) {
      return null;
    }
    return formatTermKey(calendar);
  }

  static String formatTermKey(SchoolCalendarData calendar) {
    return '${calendar.schoolCalendar.year}-${calendar.schoolCalendar.term}';
  }
}
