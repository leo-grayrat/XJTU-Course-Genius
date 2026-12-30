import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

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

class CourseBrowserPanel extends StatelessWidget {
  final String currentView;
  final TextEditingController keywordController;
  final bool loading;
  final List<dynamic> tableData;
  final List<List<String>> wishList;
  final List<Map<String, String>> volunteerSlots;
  final ValueChanged<String> onKeywordChanged;
  final VoidCallback onSearch;
  final ValueChanged<Map<String, dynamic>> onTapCourse;
  final ValueChanged<Map<String, dynamic>> onAddToWishList;
  final ValueChanged<Map<String, dynamic>> onDropCourse;

  const CourseBrowserPanel({
    super.key,
    required this.currentView,
    required this.keywordController,
    required this.loading,
    required this.tableData,
    required this.wishList,
    required this.volunteerSlots,
    required this.onKeywordChanged,
    required this.onSearch,
    required this.onTapCourse,
    required this.onAddToWishList,
    required this.onDropCourse,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        children: [
          if (currentView != 'selected') ...[
            _buildSearchBar(),
            const SizedBox(height: 14),
          ],
          Expanded(child: _buildCourseTable()),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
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
              controller: keywordController,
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
              onChanged: onKeywordChanged,
              onSubmitted: (_) => onSearch(),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              gradient: primaryGradient,
              borderRadius: BorderRadius.circular(radiusMd),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(radiusMd),
              onTap: onSearch,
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
    );
  }

  Widget _buildCourseTable() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (tableData.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded, size: 48, color: textMuted.withAlpha(80)),
            const SizedBox(height: 12),
            const Text('暂无数据',
                style: TextStyle(fontSize: 14, color: textMuted)),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: tableData.length,
      itemBuilder: (_, i) {
        final raw = tableData[i];
        if (raw is! Map) return const SizedBox.shrink();
        final item = Map<String, dynamic>.from(raw);
        final id = (item['teachingClassId'] ?? '').toString();
        final name = (item['courseName'] ?? '').toString();
        final teacher = (item['teacherName'] ?? '').toString();
        final place = (item['teachingPlace'] ?? '').toString();
        final time = (item['classTime'] ?? '').toString();
        final type = (item['classType'] ?? '').toString();
        final typeCode = (item['courseTypeCode'] ?? '').toString();
        final typeName = (item['courseTypeName'] ?? '').toString();
        final tabAccent = accentForType(type);
        final courseAccent = accentForTypeWithBase(
            typeCode.isNotEmpty ? typeCode : type, tabAccent);
        final inWish = wishList.any((e) => e.isNotEmpty && e[0] == id);

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(radiusLg),
              border: Border.all(color: borderColor),
              boxShadow: shadowSm(Colors.black),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(radiusLg),
              child: InkWell(
                borderRadius: BorderRadius.circular(radiusLg),
                onTap: () => onTapCourse(item),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 3,
                        height: 36,
                        decoration: BoxDecoration(
                          color: courseAccent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: textPrimary)),
                            const SizedBox(height: 3),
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
                      if (currentView == 'selected') ...[
                        if (volunteerSlots.isNotEmpty) _volunteerIndexChip(id),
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
                          onPressed: () => onDropCourse(item),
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
                        Container(
                          decoration: BoxDecoration(
                            gradient: primaryGradient,
                            borderRadius: BorderRadius.circular(radiusMd),
                            boxShadow: shadowSm(primaryColor),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(radiusMd),
                            onTap: () => onAddToWishList(item),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 6),
                              child: Text('+ 抢课',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ),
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

  Widget _volunteerIndexChip(String id) {
    for (final w in wishList) {
      if (w.isNotEmpty && w[0] == id && w.length > 6 && w[6].isNotEmpty) {
        final idx = w[6];
        final name = volunteerSlots.firstWhere(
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
