import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'course_browser_panel.dart';

Future<void> showCourseDetailDialog({
  required BuildContext context,
  required Map<String, dynamic> item,
  required bool showAddButton,
  required VoidCallback onAddToWishList,
}) {
  final id = (item['teachingClassId'] ?? '').toString();
  final name = (item['courseName'] ?? '').toString();
  final teacher = (item['teacherName'] ?? '').toString();
  final place = (item['teachingPlace'] ?? '').toString();
  final time = (item['classTime'] ?? '').toString();
  final type = (item['classType'] ?? '').toString();
  final typeName = (item['courseTypeName'] ?? '').toString();
  final accent = accentForType(type);

  return showDialog(
    context: context,
    builder: (ctx) => Dialog(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusXl)),
      child: Container(
        width: 420,
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withAlpha(25),
                    borderRadius: BorderRadius.circular(radiusMd),
                  ),
                  child: Icon(Icons.school_rounded, color: accent, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: textPrimary)),
                      if (type.isNotEmpty)
                        Text(
                          typeName.isNotEmpty ? typeName : courseTypeLabel(type),
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: accent),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded, size: 22),
                  splashRadius: 16,
                ),
              ],
            ),
            const SizedBox(height: 24),
            _detailRow('课程班号', id),
            _detailRow('授课教师', teacher),
            if (time.isNotEmpty) _detailRow('上课时间', time),
            if (place.isNotEmpty) _detailRow('上课地点', place),
            _detailRow(
                '课程类别', typeName.isNotEmpty ? typeName : courseTypeLabel(type)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('关闭'),
                  ),
                ),
                if (showAddButton) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        onAddToWishList();
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('加入抢课'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _detailRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 72,
          child: Text(label,
              style: const TextStyle(fontSize: 13, color: textMuted)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: textPrimary)),
        ),
      ],
    ),
  );
}
