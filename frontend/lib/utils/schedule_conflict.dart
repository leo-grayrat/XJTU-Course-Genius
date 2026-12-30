import '../models/course.dart';

class ScheduleConflictMatch {
  final String courseId;
  final String courseName;
  final int dayOfWeek;
  final int beginSection;
  final int endSection;
  final List<int> overlapWeeks;

  const ScheduleConflictMatch({
    required this.courseId,
    required this.courseName,
    required this.dayOfWeek,
    required this.beginSection,
    required this.endSection,
    this.overlapWeeks = const [],
  });

  String get dayLabel => dayOfWeekLabel(dayOfWeek);

  String get summary =>
      '$courseName (周$dayLabel $beginSection-$endSection节)';
}

String dayOfWeekLabel(int day) {
  const labels = ['', '一', '二', '三', '四', '五', '六', '日'];
  if (day >= 1 && day <= 7) return labels[day];
  return '$day';
}

final _reWeekRange = RegExp(r'(\d+)\s*[-~至]\s*(\d+)');
final _reSingleNum = RegExp(r'\d+');
final _reDay = RegExp(r'(?:星期|周)([一二三四五六日天1-7])');
final _reSection = RegExp(r'(\d+)\s*[-~至]\s*(\d+)\s*节|第?\s*(\d+)\s*节');
final _reWeekClause = RegExp(r'第?\s*[\d,\s\-~至]+周(?:\s*[（(]?[单双][）)]?)?');

List<int> parseWeekText(String weekText) {
  final s = weekText.trim();
  if (s.isEmpty) return const [];
  final hasOdd = s.contains('单');
  final hasEven = s.contains('双');
  final oddOnly = hasOdd && !hasEven;
  final evenOnly = hasEven && !hasOdd;

  final seen = <int>{};
  void addWeek(int w) {
    if (w <= 0 || w > 30) return;
    if (oddOnly && w.isEven) return;
    if (evenOnly && w.isOdd) return;
    seen.add(w);
  }

  final cleaned = s.replaceAll('，', ',').replaceAll('、', ',');
  for (final rawPart in cleaned.split(',')) {
    final part = rawPart.trim();
    if (part.isEmpty) continue;
    final rm = _reWeekRange.firstMatch(part);
    if (rm != null) {
      var start = int.tryParse(rm.group(1)!) ?? 0;
      var end = int.tryParse(rm.group(2)!) ?? 0;
      if (start > end) {
        final t = start;
        start = end;
        end = t;
      }
      for (var w = start; w <= end; w++) {
        addWeek(w);
      }
      continue;
    }
    final sm = _reSingleNum.firstMatch(part);
    if (sm != null) {
      final w = int.tryParse(sm.group(0)!) ?? 0;
      addWeek(w);
    }
  }
  final out = seen.toList()..sort();
  return out;
}

int _dayFromToken(String token) {
  switch (token) {
    case '一':
    case '1':
      return 1;
    case '二':
    case '2':
      return 2;
    case '三':
    case '3':
      return 3;
    case '四':
    case '4':
      return 4;
    case '五':
    case '5':
      return 5;
    case '六':
    case '6':
      return 6;
    case '日':
    case '天':
    case '7':
      return 7;
    default:
      return 0;
  }
}

List<ScheduleSlot> parseScheduleSlotsFromText(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return const [];
  final normalized = trimmed.replaceAll('；', ';').replaceAll('，', ',');
  final segments = <String>[];
  for (final semi in normalized.split(';')) {
    for (final comma in semi.split(',')) {
      final seg = comma.trim();
      if (seg.isNotEmpty) segments.add(seg);
    }
  }

  final slots = <ScheduleSlot>[];
  for (final seg in segments) {
    final dm = _reDay.firstMatch(seg);
    if (dm == null) continue;
    final day = _dayFromToken(dm.group(1)!);
    if (day == 0) continue;
    final sm = _reSection.firstMatch(seg);
    if (sm == null) continue;
    int beginSec = 0;
    int endSec = 0;
    if (sm.group(1) != null && sm.group(2) != null) {
      beginSec = int.tryParse(sm.group(1)!) ?? 0;
      endSec = int.tryParse(sm.group(2)!) ?? 0;
    } else if (sm.group(3) != null) {
      beginSec = int.tryParse(sm.group(3)!) ?? 0;
      endSec = beginSec;
    }
    if (beginSec <= 0) continue;
    if (endSec < beginSec) endSec = beginSec;

    final wm = _reWeekClause.firstMatch(seg);
    final weekText = wm?.group(0)?.trim() ?? '';
    final place = seg.substring(sm.end).trim();
    slots.add(ScheduleSlot(
      dayOfWeek: day,
      beginSection: beginSec,
      endSection: endSec,
      weeks: parseWeekText(weekText),
      weekText: weekText,
      place: place,
    ));
  }
  return slots;
}

/// Returns structured schedule slots from a raw course map, falling back to
/// parsing `classTime` and `teachingPlace` when `scheduleSlots` is absent.
List<ScheduleSlot> extractScheduleSlots(Map<String, dynamic> courseMap) {
  final raw = courseMap['scheduleSlots'];
  if (raw is List && raw.isNotEmpty) {
    final parsed = raw
        .whereType<Map>()
        .map((e) => ScheduleSlot.fromJson(Map<String, dynamic>.from(e)))
        .where((s) => s.dayOfWeek >= 1 && s.dayOfWeek <= 7 && s.beginSection > 0)
        .toList();
    if (parsed.isNotEmpty) return parsed;
  }
  final classTime = (courseMap['classTime'] ?? '').toString();
  final place = (courseMap['teachingPlace'] ?? '').toString();
  if (classTime.isNotEmpty) {
    final fromTime = parseScheduleSlotsFromText(classTime);
    if (fromTime.isNotEmpty) {
      return fromTime
          .map((s) => s.place.isEmpty && place.isNotEmpty
              ? ScheduleSlot(
                  dayOfWeek: s.dayOfWeek,
                  beginSection: s.beginSection,
                  endSection: s.endSection,
                  weeks: s.weeks,
                  weekText: s.weekText,
                  place: place,
                )
              : s)
          .toList();
    }
  }
  if (place.isNotEmpty) {
    return parseScheduleSlotsFromText(place);
  }
  return const [];
}

/// Checks whether two schedule slots overlap in weekday, section, and week.
List<int>? overlapWeeksForSlots(ScheduleSlot a, ScheduleSlot b) {
  if (a.dayOfWeek != b.dayOfWeek) return null;
  final start = a.beginSection > b.beginSection ? a.beginSection : b.beginSection;
  final end = a.endSection < b.endSection ? a.endSection : b.endSection;
  if (start > end) return null;

  if (a.weeks.isEmpty || b.weeks.isEmpty) {
    return const [];
  }
  final setB = b.weeks.toSet();
  final common = a.weeks.where(setB.contains).toList()..sort();
  if (common.isEmpty) return null;
  return common;
}

/// Finds all conflicts between [candidate] and [selectedCourses].
List<ScheduleConflictMatch> findScheduleConflicts(
  Map<String, dynamic> candidate,
  List<Map<String, dynamic>> selectedCourses,
) {
  final candId = (candidate['teachingClassId'] ?? '').toString();
  final candSlots = extractScheduleSlots(candidate);
  if (candSlots.isEmpty || selectedCourses.isEmpty) return const [];

  final matches = <ScheduleConflictMatch>[];
  final seenKeys = <String>{};

  for (final sel in selectedCourses) {
    final selId = (sel['teachingClassId'] ?? '').toString();
    if (candId.isNotEmpty && selId == candId) continue;
    final selName = (sel['courseName'] ?? selId).toString();
    final selSlots = extractScheduleSlots(sel);
    for (final cs in candSlots) {
      for (final ss in selSlots) {
        final overlap = overlapWeeksForSlots(cs, ss);
        if (overlap == null) continue;
        final beginSec =
            cs.beginSection > ss.beginSection ? cs.beginSection : ss.beginSection;
        final endSec =
            cs.endSection < ss.endSection ? cs.endSection : ss.endSection;
        final key = '$selId:${cs.dayOfWeek}:$beginSec-$endSec';
        if (seenKeys.add(key)) {
          matches.add(ScheduleConflictMatch(
            courseId: selId,
            courseName: selName,
            dayOfWeek: cs.dayOfWeek,
            beginSection: beginSec,
            endSection: endSec,
            overlapWeeks: overlap,
          ));
        }
      }
    }
  }
  return matches;
}
