import 'package:flutter/material.dart';
import '../../models/course.dart';
import '../../theme/app_theme.dart';
import '../../utils/schedule_conflict.dart';

class TimetablePanel extends StatefulWidget {
  final List<Map<String, dynamic>> selectedCourses;
  final List<Map<String, dynamic>> wishCourses;
  final ValueChanged<Map<String, dynamic>> onTapCourse;

  const TimetablePanel({
    super.key,
    required this.selectedCourses,
    required this.wishCourses,
    required this.onTapCourse,
  });

  @override
  State<TimetablePanel> createState() => _TimetablePanelState();
}

class _TimetableBlock {
  final Map<String, dynamic> course;
  final ScheduleSlot slot;
  final bool isWish;
  final bool isConflict;

  const _TimetableBlock({
    required this.course,
    required this.slot,
    required this.isWish,
    required this.isConflict,
  });
}

class _TimetablePanelState extends State<TimetablePanel> {
  int _selectedWeek = 0; // 0 = 全部周
  bool _showWishOverlay = true;

  static const _maxSections = 12;
  static const _rowHeight = 46.0;
  static const _timeColWidth = 52.0;
  static const _headerHeight = 36.0;
  static const _days = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  List<_TimetableBlock> _buildBlocks() {
    final blocks = <_TimetableBlock>[];

    bool matchesWeek(ScheduleSlot slot) {
      if (_selectedWeek == 0) return true;
      if (slot.weeks.isEmpty) return true;
      return slot.weeks.contains(_selectedWeek);
    }

    for (final c in widget.selectedCourses) {
      for (final slot in extractScheduleSlots(c)) {
        if (!matchesWeek(slot)) continue;
        blocks.add(_TimetableBlock(
          course: c,
          slot: slot,
          isWish: false,
          isConflict: false,
        ));
      }
    }

    if (_showWishOverlay) {
      for (final c in widget.wishCourses) {
        for (final slot in extractScheduleSlots(c)) {
          if (!matchesWeek(slot)) continue;
          blocks.add(_TimetableBlock(
            course: c,
            slot: slot,
            isWish: true,
            isConflict: false,
          ));
        }
      }
    }

    // Mark overlapping blocks as conflicting
    final conflictFlags = List<bool>.filled(blocks.length, false);
    for (int i = 0; i < blocks.length; i++) {
      for (int j = i + 1; j < blocks.length; j++) {
        final aId = (blocks[i].course['teachingClassId'] ?? '').toString();
        final bId = (blocks[j].course['teachingClassId'] ?? '').toString();
        if (aId.isNotEmpty && aId == bId) continue;
        final overlap = overlapWeeksForSlots(blocks[i].slot, blocks[j].slot);
        if (overlap != null) {
          conflictFlags[i] = true;
          conflictFlags[j] = true;
        }
      }
    }

    return [
      for (int i = 0; i < blocks.length; i++)
        _TimetableBlock(
          course: blocks[i].course,
          slot: blocks[i].slot,
          isWish: blocks[i].isWish,
          isConflict: conflictFlags[i],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final blocks = _buildBlocks();
    final conflictCount = blocks.where((b) => b.isConflict).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(
                '我的课表',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(width: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(radiusSm),
                  border: Border.all(color: borderColor),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedWeek,
                    isDense: true,
                    items: [
                      const DropdownMenuItem(
                        value: 0,
                        child: Text('全部周', style: TextStyle(fontSize: 12.5)),
                      ),
                      for (int w = 1; w <= 20; w++)
                        DropdownMenuItem(
                          value: w,
                          child: Text('第 $w 周',
                              style: const TextStyle(fontSize: 12.5)),
                        ),
                    ],
                    onChanged: (v) => setState(() => _selectedWeek = v ?? 0),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilterChip(
                label: const Text('叠加待抢课程', style: TextStyle(fontSize: 12)),
                selected: _showWishOverlay,
                onSelected: (v) => setState(() => _showWishOverlay = v),
                visualDensity: VisualDensity.compact,
                side: const BorderSide(color: borderColor),
              ),
              const Spacer(),
              _legendChip('已选', primaryColor, solid: true),
              const SizedBox(width: 8),
              _legendChip('待抢', accentPurple, solid: false),
              if (conflictCount > 0) ...[
                const SizedBox(width: 8),
                _legendChip('冲突 ($conflictCount)', dangerColor, solid: false),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(radiusLg),
                border: Border.all(color: borderColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: blocks.isEmpty
                  ? const Center(
                      child: Text(
                        '暂无可显示的课表时段',
                        style: TextStyle(fontSize: 14, color: textMuted),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final colWidth =
                            (constraints.maxWidth - _timeColWidth) / 7;
                        const gridHeight = _maxSections * _rowHeight;
                        return Column(
                          children: [
                            _buildDayHeader(colWidth),
                            Expanded(
                              child: SingleChildScrollView(
                                child: SizedBox(
                                  height: gridHeight,
                                  child: Stack(
                                    children: [
                                      _buildGridBackground(colWidth),
                                      ..._buildBlockWidgets(blocks, colWidth),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendChip(String label, Color color, {required bool solid}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: solid ? color.withAlpha(45) : color.withAlpha(18),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: color, width: solid ? 1 : 1.5),
          ),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: const TextStyle(fontSize: 11.5, color: textSecondary)),
      ],
    );
  }

  Widget _buildDayHeader(double colWidth) {
    return Container(
      height: _headerHeight,
      decoration: const BoxDecoration(
        color: surfaceSecondary,
        border: Border(bottom: BorderSide(color: borderColor, width: 0.5)),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: _timeColWidth,
            child: Center(
              child: Text('节次',
                  style: TextStyle(fontSize: 11, color: textMuted)),
            ),
          ),
          for (final d in _days)
            SizedBox(
              width: colWidth,
              child: Center(
                child: Text(
                  d,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGridBackground(double colWidth) {
    return Column(
      children: [
        for (int sec = 1; sec <= _maxSections; sec++)
          Container(
            height: _rowHeight,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: sec == 4 || sec == 8 ? borderColor : borderLight,
                  width: sec == 4 || sec == 8 ? 1 : 0.5,
                ),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: _timeColWidth,
                  child: Center(
                    child: Text(
                      '$sec',
                      style: const TextStyle(fontSize: 11, color: textMuted),
                    ),
                  ),
                ),
                for (int d = 0; d < 7; d++)
                  Container(
                    width: colWidth,
                    decoration: const BoxDecoration(
                      border: Border(
                        left: BorderSide(color: borderLight, width: 0.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _buildBlockWidgets(
      List<_TimetableBlock> blocks, double colWidth) {
    final widgets = <Widget>[];
    for (final b in blocks) {
      final day = b.slot.dayOfWeek;
      if (day < 1 || day > 7) continue;
      final start = b.slot.beginSection.clamp(1, _maxSections);
      final end = b.slot.endSection.clamp(start, _maxSections);
      final top = (start - 1) * _rowHeight + 2;
      final height = (end - start + 1) * _rowHeight - 4;
      final left = _timeColWidth + (day - 1) * colWidth + 3;
      final width = (colWidth - 6).clamp(10.0, double.infinity);

      final courseName = (b.course['courseName'] ?? '').toString();
      final place = b.slot.place.isNotEmpty
          ? b.slot.place
          : (b.course['teachingPlace'] ?? '').toString();
      final baseColor = b.isConflict
          ? dangerColor
          : (b.isWish ? accentPurple : primaryColor);
      final bg = b.isConflict
          ? dangerColor.withAlpha(26)
          : (b.isWish ? accentPurple.withAlpha(20) : primaryColor.withAlpha(26));

      widgets.add(
        Positioned(
          top: top,
          left: left,
          width: width,
          height: height,
          child: Material(
            color: bg,
            borderRadius: BorderRadius.circular(radiusSm),
            child: InkWell(
              borderRadius: BorderRadius.circular(radiusSm),
              onTap: () => widget.onTapCourse(b.course),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radiusSm),
                  border: Border.all(
                    color: baseColor.withAlpha(b.isWish || b.isConflict ? 200 : 120),
                    width: b.isConflict ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.isWish ? '[待抢] $courseName' : courseName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: baseColor,
                        height: 1.2,
                      ),
                    ),
                    if (place.isNotEmpty && height >= 46) ...[
                      const SizedBox(height: 2),
                      Text(
                        place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return widgets;
  }
}
