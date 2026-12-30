import 'package:flutter_test/flutter_test.dart';
import 'package:xjtu_course_genius/models/course.dart';
import 'package:xjtu_course_genius/utils/schedule_conflict.dart';

void main() {
  group('parseWeekText', () {
    test('parses ranges, odd/even weeks, and mixed lists', () {
      expect(parseWeekText('1-4周'), [1, 2, 3, 4]);
      expect(parseWeekText('1-6周(单)'), [1, 3, 5]);
      expect(parseWeekText('1-6周(双)'), [2, 4, 6]);
      expect(parseWeekText('1-2,5-6周'), [1, 2, 5, 6]);
      expect(parseWeekText('第5周'), [5]);
      expect(parseWeekText(''), isEmpty);
    });
  });

  group('overlapWeeksForSlots & findScheduleConflicts', () {
    test('non-overlapping odd/even weeks do not conflict', () {
      const a = ScheduleSlot(
        dayOfWeek: 1,
        beginSection: 1,
        endSection: 2,
        weeks: [1, 3, 5, 7],
      );
      const b = ScheduleSlot(
        dayOfWeek: 1,
        beginSection: 1,
        endSection: 2,
        weeks: [2, 4, 6, 8],
      );
      expect(overlapWeeksForSlots(a, b), isNull);
    });

    test('detects overlapping course from structured slots and fallback text', () {
      final selected = [
        {
          'teachingClassId': 'MATH01',
          'courseName': '高等数学',
          'classTime': '1-8周 星期一 1-2节',
          'teachingPlace': '中2-1201',
        },
      ];
      final candidate = {
        'teachingClassId': 'CHEM01',
        'courseName': '分析化学与社会发展',
        'scheduleSlots': [
          {
            'dayOfWeek': 1,
            'beginSection': 2,
            'endSection': 3,
            'weeks': [3, 4, 5],
            'weekText': '3-5周',
            'place': '东2-337',
          },
        ],
      };

      final matches = findScheduleConflicts(candidate, selected);
      expect(matches, hasLength(1));
      expect(matches.first.courseName, '高等数学');
      expect(matches.first.dayOfWeek, 1);
      expect(matches.first.beginSection, 2);
      expect(matches.first.endSection, 2);
      expect(matches.first.overlapWeeks, [3, 4, 5]);
    });

    test('ignores conflict with itself', () {
      final selected = [
        {
          'teachingClassId': 'SAME01',
          'courseName': '同一门课',
          'classTime': '1-8周 星期三 5-6节',
        },
      ];
      expect(findScheduleConflicts(selected.first, selected), isEmpty);
    });
  });
}
