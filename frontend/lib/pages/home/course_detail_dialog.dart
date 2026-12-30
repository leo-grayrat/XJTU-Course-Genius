import 'package:flutter/material.dart';
import '../../models/course.dart';
import '../../theme/app_theme.dart';
import '../../utils/schedule_conflict.dart';
import 'course_browser_panel.dart';

Future<void> showCourseDetailDialog({
  required BuildContext context,
  required Map<String, dynamic> item,
  required bool showAddButton,
  CapacityInfo? liveCapacity,
  List<ScheduleConflictMatch> conflicts = const [],
  Future<CapacityInfo?> Function()? onRefreshCapacity,
  VoidCallback? onAddToWishList,
}) {
  return showDialog(
    context: context,
    builder: (_) => _CourseDetailDialog(
      item: item,
      showAddButton: showAddButton,
      initialLiveCapacity: liveCapacity,
      conflicts: conflicts,
      onRefreshCapacity: onRefreshCapacity,
      onAddToWishList: onAddToWishList,
    ),
  );
}

class _CourseDetailDialog extends StatefulWidget {
  final Map<String, dynamic> item;
  final bool showAddButton;
  final CapacityInfo? initialLiveCapacity;
  final List<ScheduleConflictMatch> conflicts;
  final Future<CapacityInfo?> Function()? onRefreshCapacity;
  final VoidCallback? onAddToWishList;

  const _CourseDetailDialog({
    required this.item,
    required this.showAddButton,
    required this.initialLiveCapacity,
    required this.conflicts,
    required this.onRefreshCapacity,
    required this.onAddToWishList,
  });

  @override
  State<_CourseDetailDialog> createState() => _CourseDetailDialogState();
}

class _CourseDetailDialogState extends State<_CourseDetailDialog> {
  CapacityInfo? _live;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _live = widget.initialLiveCapacity;
  }

  Future<void> _refreshCap() async {
    if (widget.onRefreshCapacity == null) return;
    setState(() => _refreshing = true);
    try {
      final info = await widget.onRefreshCapacity!();
      if (mounted && info != null) {
        setState(() => _live = info);
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final id = (item['teachingClassId'] ?? '').toString();
    final name = (item['courseName'] ?? '').toString();
    final teacher = (item['teacherName'] ?? '').toString();
    final place = (item['teachingPlace'] ?? '').toString();
    final time = (item['classTime'] ?? '').toString();
    final type = (item['classType'] ?? '').toString();
    final typeName = (item['courseTypeName'] ?? '').toString();
    final credit = (item['credit'] ?? '').toString();
    final firstVol = item['numberOfFirstVolunteer']?.toString() ?? '';
    final conflictDesc = (item['conflictDesc'] ?? '').toString();
    final serverConflict = item['isConflict'] == true;
    final accent = accentForType(type);

    String capacityText = '暂无数据';
    if (_live != null && _live!.error.isEmpty && _live!.capacity > 0) {
      final remain = _live!.capacity - _live!.selected;
      capacityText =
          '${_live!.selected} / ${_live!.capacity} (余 ${remain > 0 ? remain : 0}) [实时]';
    } else {
      final cap = int.tryParse('${item['classCapacity'] ?? 0}') ?? 0;
      final sel = int.tryParse('${item['numberOfSelected'] ?? 0}') ?? 0;
      if (cap > 0) {
        final remain = cap - sel;
        capacityText = '$sel / $cap (余 ${remain > 0 ? remain : 0})';
      }
    }

    return Dialog(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusXl)),
      child: Container(
        width: 440,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withAlpha(25),
                    borderRadius: BorderRadius.circular(radiusMd),
                  ),
                  child: Icon(Icons.school_rounded, color: accent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: textPrimary)),
                      if (type.isNotEmpty)
                        Text(
                          typeName.isNotEmpty
                              ? typeName
                              : courseTypeLabel(type),
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: accent),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _detailRow('课程班号', id),
            _detailRow('授课教师', teacher),
            if (credit.isNotEmpty) _detailRow('课程学分', credit),
            if (time.isNotEmpty) _detailRow('上课时间', time),
            if (place.isNotEmpty) _detailRow('上课地点', place),
            _detailRow('已选/容量', capacityText),
            if (firstVol.isNotEmpty && firstVol != '0')
              _detailRow('一志愿数', firstVol),
            _detailRow(
              '课程类别',
              typeName.isNotEmpty ? typeName : courseTypeLabel(type),
            ),
            if (serverConflict || widget.conflicts.isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: dangerColor.withAlpha(18),
                  borderRadius: BorderRadius.circular(radiusSm),
                  border: Border.all(color: dangerColor.withAlpha(60)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '时间冲突提醒',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: dangerColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (widget.conflicts.isNotEmpty)
                      ...widget.conflicts.map((m) => Text(
                            '• ${m.summary}',
                            style: const TextStyle(
                                fontSize: 12, color: textPrimary),
                          ))
                    else
                      Text(
                        conflictDesc.isNotEmpty
                            ? conflictDesc
                            : '服务端标记与已选课程存在冲突',
                        style:
                            const TextStyle(fontSize: 12, color: textPrimary),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            Row(
              children: [
                if (widget.onRefreshCapacity != null) ...[
                  OutlinedButton.icon(
                    onPressed: _refreshing ? null : _refreshCap,
                    icon: _refreshing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('实时人数'),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('关闭'),
                  ),
                ),
                if (widget.showAddButton && widget.onAddToWishList != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onAddToWishList!();
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('加入抢课'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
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
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: textPrimary)),
          ),
        ],
      ),
    );
  }
}
