import 'package:flutter/material.dart';
import '../../models/course.dart';
import '../../theme/app_theme.dart';
import '../../utils/schedule_conflict.dart';

String courseTypeLabel(String type) {
  const labels = {
    'TJKC': '主修',
    'FANKC': '方案内',
    'FAWKC': '方案外',
    'XGXK': '通识',
    'TYKC': '体育',
  };
  return labels[type] ?? type;
}

class CourseBrowserPanel extends StatefulWidget {
  final String currentView;
  final TextEditingController keywordController;
  final bool loading;
  final bool refreshingCapacity;
  final List<dynamic> tableData;
  final List<Map<String, dynamic>> selectedCourses;
  final Map<String, CapacityInfo> capacityMap;
  final List<List<String>> wishList;
  final List<Map<String, String>> volunteerSlots;
  final ValueChanged<String> onKeywordChanged;
  final VoidCallback onSearch;
  final VoidCallback onForceRefresh;
  final ValueChanged<List<String>> onRefreshCapacities;
  final ValueChanged<Map<String, dynamic>> onTapCourse;
  final ValueChanged<Map<String, dynamic>> onAddToWishList;
  final ValueChanged<Map<String, dynamic>> onDropCourse;

  const CourseBrowserPanel({
    super.key,
    required this.currentView,
    required this.keywordController,
    required this.loading,
    this.refreshingCapacity = false,
    required this.tableData,
    required this.selectedCourses,
    required this.capacityMap,
    required this.wishList,
    required this.volunteerSlots,
    required this.onKeywordChanged,
    required this.onSearch,
    required this.onForceRefresh,
    required this.onRefreshCapacities,
    required this.onTapCourse,
    required this.onAddToWishList,
    required this.onDropCourse,
  });

  @override
  State<CourseBrowserPanel> createState() => _CourseBrowserPanelState();
}

class _CourseBrowserPanelState extends State<CourseBrowserPanel> {
  bool _onlyAvailable = false;
  bool _hideConflict = false;

  (int selected, int capacity, bool isFull, bool hasData) _resolveCapacity(
      Map<String, dynamic> item) {
    final id = (item['teachingClassId'] ?? '').toString();
    final live = widget.capacityMap[id];
    if (live != null && live.error.isEmpty && live.capacity > 0) {
      return (live.selected, live.capacity, !live.hasRoom, true);
    }
    final cap = _intField(item['classCapacity']);
    final sel = _intField(item['numberOfSelected']);
    final isFull = item['isFull'] == true || (cap > 0 && sel >= cap);
    if (cap > 0) {
      return (sel, cap, isFull, true);
    }
    return (0, 0, item['isFull'] == true, false);
  }

  List<ScheduleConflictMatch> _resolveConflicts(Map<String, dynamic> item) {
    if (widget.currentView == 'selected') return const [];
    return findScheduleConflicts(item, widget.selectedCourses);
  }

  List<Map<String, dynamic>> _filteredItems() {
    final items = <Map<String, dynamic>>[];
    for (final raw in widget.tableData) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      if (widget.currentView != 'selected') {
        if (_onlyAvailable) {
          final cap = _resolveCapacity(item);
          if (cap.$4 && cap.$3) continue;
          if (!cap.$4 && item['isFull'] == true) continue;
        }
        if (_hideConflict) {
          final localConflicts = _resolveConflicts(item);
          final serverConflict = item['isConflict'] == true;
          if (serverConflict || localConflicts.isNotEmpty) continue;
        }
      }
      items.add(item);
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        children: [
          if (widget.currentView != 'selected') ...[
            _buildSearchAndFilters(filtered),
            const SizedBox(height: 12),
          ],
          Expanded(child: _buildCourseTable(filtered)),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilters(List<Map<String, dynamic>> filtered) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(radiusLg),
            border: Border.all(color: borderColor),
            boxShadow: shadowSm(Colors.black),
          ),
          child: Row(
            children: [
              const SizedBox(width: 8),
              const Icon(Icons.search_rounded, color: textMuted, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: widget.keywordController,
                  decoration: const InputDecoration(
                    hintText: '搜索课程名称或教师...',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                    isDense: true,
                  ),
                  style: const TextStyle(fontSize: 14, color: textPrimary),
                  onChanged: widget.onKeywordChanged,
                  onSubmitted: (_) => widget.onSearch(),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: '刷新当前列表（跳过缓存）',
                child: IconButton(
                  onPressed: widget.loading ? null : widget.onForceRefresh,
                  icon: const Icon(Icons.refresh_rounded,
                      size: 19, color: textSecondary),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: 4),
              Container(
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(radiusMd),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(radiusMd),
                  onTap: widget.onSearch,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Icon(Icons.search_rounded,
                        color: Colors.white, size: 20),
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterChip(
              label: const Text('仅看有余量', style: TextStyle(fontSize: 12)),
              selected: _onlyAvailable,
              onSelected: (v) => setState(() => _onlyAvailable = v),
              visualDensity: VisualDensity.compact,
              side: const BorderSide(color: borderColor),
            ),
            FilterChip(
              label: const Text('隐藏冲突', style: TextStyle(fontSize: 12)),
              selected: _hideConflict,
              onSelected: (v) => setState(() => _hideConflict = v),
              visualDensity: VisualDensity.compact,
              side: const BorderSide(color: borderColor),
            ),
            ActionChip(
              avatar: widget.refreshingCapacity
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.groups_outlined, size: 15),
              label: const Text('刷新可见人数', style: TextStyle(fontSize: 12)),
              visualDensity: VisualDensity.compact,
              side: const BorderSide(color: borderColor),
              onPressed: widget.refreshingCapacity || filtered.isEmpty
                  ? null
                  : () {
                      final ids = filtered
                          .take(30)
                          .map((e) => (e['teachingClassId'] ?? '').toString())
                          .where((id) => id.isNotEmpty)
                          .toList();
                      widget.onRefreshCapacities(ids);
                    },
            ),
            Text(
              '共 ${filtered.length} 门',
              style: const TextStyle(fontSize: 12, color: textMuted),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCourseTable(List<Map<String, dynamic>> items) {
    if (widget.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded, size: 48, color: textMuted.withAlpha(80)),
            const SizedBox(height: 12),
            const Text('暂无匹配课程',
                style: TextStyle(fontSize: 14, color: textMuted)),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (_, i) {
        final item = items[i];
        final id = (item['teachingClassId'] ?? '').toString();
        final name = (item['courseName'] ?? '').toString();
        final teacher = (item['teacherName'] ?? '').toString();
        final place = (item['teachingPlace'] ?? '').toString();
        final time = (item['classTime'] ?? '').toString();
        final type = (item['classType'] ?? '').toString();
        final typeCode = (item['courseTypeCode'] ?? '').toString();
        final typeName = (item['courseTypeName'] ?? '').toString();
        final credit = (item['credit'] ?? '').toString();
        final serverConflict = item['isConflict'] == true;
        final conflictDesc = (item['conflictDesc'] ?? '').toString();
        final isChosen = widget.currentView != 'selected' &&
            (item['isChosen'] == true ||
                widget.selectedCourses
                    .any((s) => (s['teachingClassId'] ?? '').toString() == id));
        final cap = _resolveCapacity(item);
        final localConflicts = _resolveConflicts(item);
        final hasConflict = serverConflict || localConflicts.isNotEmpty;

        final tabAccent = accentForType(type);
        final courseAccent = accentForTypeWithBase(
            typeCode.isNotEmpty ? typeCode : type, tabAccent);
        final inWish = widget.wishList.any((e) => e.isNotEmpty && e[0] == id);

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(radiusLg),
              border: Border.all(
                color: hasConflict ? dangerColor.withAlpha(90) : borderColor,
              ),
              boxShadow: shadowSm(Colors.black),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(radiusLg),
              child: InkWell(
                borderRadius: BorderRadius.circular(radiusLg),
                onTap: () => widget.onTapCourse(item),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 3,
                        height: 44,
                        decoration: BoxDecoration(
                          color: hasConflict ? dangerColor : courseAccent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(name,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: textPrimary)),
                                if (credit.isNotEmpty)
                                  _tag('$credit 学分', textSecondary,
                                      surfaceSecondary),
                                if (cap.$4)
                                  _capacityBadge(cap.$1, cap.$2, cap.$3),
                                if (isChosen)
                                  _tag('已选', successColor,
                                      successColor.withAlpha(22)),
                                if (hasConflict)
                                  Tooltip(
                                    message: localConflicts.isNotEmpty
                                        ? localConflicts
                                            .map((m) => m.summary)
                                            .join('\n')
                                        : (conflictDesc.isNotEmpty
                                            ? conflictDesc
                                            : '与已选课程存在冲突'),
                                    child: _tag(
                                      localConflicts.isNotEmpty
                                          ? '冲突: ${localConflicts.first.courseName}'
                                          : '时间冲突',
                                      dangerColor,
                                      dangerColor.withAlpha(20),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(children: [
                              const Icon(Icons.person_outline_rounded,
                                  size: 13, color: textMuted),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(teacher,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 12, color: textSecondary)),
                              ),
                              if (place.isNotEmpty) ...[
                                const SizedBox(width: 14),
                                const Icon(Icons.location_on_outlined,
                                    size: 13, color: textMuted),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(place,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 12, color: textSecondary)),
                                ),
                              ],
                            ]),
                            if (time.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Row(children: [
                                  const Icon(Icons.access_time_rounded,
                                      size: 13, color: textMuted),
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(time,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: textSecondary)),
                                  ),
                                ]),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (widget.currentView == 'selected') ...[
                        if (widget.volunteerSlots.isNotEmpty)
                          _volunteerIndexChip(id),
                        if (type.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: courseAccent.withAlpha(25),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              typeName.isNotEmpty
                                  ? typeName
                                  : courseTypeLabel(type),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: courseAccent,
                              ),
                            ),
                          ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 20, color: dangerColor),
                          tooltip: '退课',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                              minWidth: 32, minHeight: 32),
                          onPressed: () => widget.onDropCourse(item),
                        ),
                      ] else if (inWish)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: successColor.withAlpha(25),
                            borderRadius: BorderRadius.circular(radiusSm),
                          ),
                          child: const Text('已添加',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: successColor)),
                        )
                      else
                        FilledButton(
                          onPressed: () => widget.onAddToWishList(item),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('+ 抢课',
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _capacityBadge(int selected, int capacity, bool isFull) {
    final ratio = capacity > 0 ? selected / capacity : 0.0;
    final Color fg;
    final Color bg;
    if (isFull || selected >= capacity) {
      fg = dangerColor;
      bg = dangerColor.withAlpha(20);
    } else if (ratio >= 0.85) {
      fg = warningColor;
      bg = warningColor.withAlpha(24);
    } else {
      fg = successColor;
      bg = successColor.withAlpha(22);
    }
    return _tag('$selected/$capacity', fg, bg);
  }

  Widget _tag(String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }

  Widget _volunteerIndexChip(String id) {
    for (final w in widget.wishList) {
      if (w.isNotEmpty && w[0] == id && w.length > 6 && w[6].isNotEmpty) {
        final idx = w[6];
        final name = widget.volunteerSlots.firstWhere(
              (s) => s['grade'] == idx,
              orElse: () => {'name': '第$idx志愿'},
            )['name'] ??
            '第$idx志愿';
        return Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: primaryColor.withAlpha(25),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(name,
              style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: primaryColor)),
        );
      }
    }
    return const SizedBox.shrink();
  }
}

int _intField(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim()) ?? 0;
  return 0;
}
