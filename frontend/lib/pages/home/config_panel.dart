import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class ConfigPanel extends StatelessWidget {
  final List<List<String>> wishList;
  final List<List<String>> delCourses;
  final List<Map<String, String>> volunteerSlots;
  final Map<String, String> courseNameCache;
  final VoidCallback onReload;
  final VoidCallback onSave;
  final void Function(int idx, String name) onConfirmRemove;
  final void Function(int idx, String volunteerGrade) onChangeVolunteer;
  final ValueChanged<int> onPickConflict;
  final void Function(int idx, String courseId) onRemoveConflict;

  const ConfigPanel({
    super.key,
    required this.wishList,
    required this.delCourses,
    required this.volunteerSlots,
    required this.courseNameCache,
    required this.onReload,
    required this.onSave,
    required this.onConfirmRemove,
    required this.onChangeVolunteer,
    required this.onPickConflict,
    required this.onRemoveConflict,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('抢课配置',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: textPrimary)),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: onReload,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('读取'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: textSecondary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: onSave,
                icon: const Icon(Icons.save_rounded, size: 18),
                label: const Text('保存'),
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (wishList.isEmpty)
            Container(
              margin: const EdgeInsets.only(top: 32),
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(radiusXl),
                border: Border.all(color: borderColor),
                boxShadow: shadowSm(Colors.black),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bookmark_add_outlined,
                      size: 48, color: textMuted.withAlpha(100)),
                  const SizedBox(height: 12),
                  const Text('暂无课程',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: textSecondary)),
                  const SizedBox(height: 4),
                  const Text('在课程浏览页面点击"+"添加需要抢课的课程',
                      style: TextStyle(fontSize: 13, color: textMuted)),
                ],
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: wishList.length,
                itemBuilder: (_, i) => _buildWishCard(context, i),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWishCard(BuildContext context, int i) {
    final c = wishList[i];
    final conflicts = i < delCourses.length ? delCourses[i] : <String>[];
    final id = c.isNotEmpty ? c[0] : '?';
    final name = c.length > 1 ? c[1] : '?';
    final teacher = c.length > 2 ? c[2] : '';
    final place = c.length > 3 ? c[3] : '';
    final type = c.length > 4 ? c[4] : '';
    final cv = c.length > 6 ? c[6] : '';
    final accent = accentForType(type);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(radiusLg),
        border: Border.all(color: borderColor),
        boxShadow: shadowSm(Colors.black),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: accent.withAlpha(25),
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          child: Center(
            child: Text('${i + 1}',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: accent)),
          ),
        ),
        title: Text(name,
            style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: textPrimary)),
        subtitle: Row(
          children: [
            if (teacher.isNotEmpty) ...[
              Flexible(
                child: Text(teacher,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11.5, color: textSecondary)),
              ),
              const SizedBox(width: 10),
            ],
            if (place.isNotEmpty)
              Expanded(
                child: Text(place,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11.5, color: textMuted)),
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (conflicts.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: warningColor.withAlpha(25),
                  borderRadius: BorderRadius.circular(radiusSm),
                ),
                child: Text('${conflicts.length}',
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: warningColor)),
              ),
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(radiusSm),
              onTap: () => onConfirmRemove(i, name),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.delete_outline_rounded,
                    color: dangerColor, size: 20),
              ),
            ),
          ],
        ),
        children: [
          Row(
            children: [
              const Icon(Icons.tag, size: 14, color: textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(id,
                    style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w500,
                        color: textSecondary)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                if (volunteerSlots.isNotEmpty) ...[
                  Builder(
                    builder: (ctx) {
                      final slot = volunteerSlots.firstWhere(
                        (s) => s['grade'] == cv,
                        orElse: () => volunteerSlots.first,
                      );
                      final slotName =
                          slot['name'] ?? slot['grade'] ?? '志愿';
                      return GestureDetector(
                        onTap: () {
                          final box =
                              ctx.findRenderObject()! as RenderBox;
                          final offset = box.localToGlobal(Offset.zero);
                          showMenu<String>(
                            context: ctx,
                            position: RelativeRect.fromLTRB(
                              offset.dx,
                              offset.dy + box.size.height + 2,
                              offset.dx + box.size.width,
                              offset.dy + box.size.height + 2,
                            ),
                            items: volunteerSlots
                                .map((s) => PopupMenuItem<String>(
                                      value: s['grade'],
                                      height: 36,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12),
                                      child: Text(s['name'] ?? '',
                                          style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: textPrimary)),
                                    ))
                                .toList(),
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(radiusSm)),
                            color: surfaceColor,
                            elevation: 8,
                          ).then((v) {
                            if (v != null) {
                              onChangeVolunteer(i, v);
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: surfaceSecondary,
                            borderRadius:
                                BorderRadius.circular(radiusSm),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.flag_rounded,
                                  size: 13, color: primaryColor),
                              const SizedBox(width: 4),
                              Text(slotName,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: textPrimary)),
                              const SizedBox(width: 2),
                              const Icon(Icons.arrow_drop_down_rounded,
                                  size: 15, color: textSecondary),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => onPickConflict(i),
                    icon: const Icon(Icons.add_rounded, size: 15),
                    label: const Text('添加冲突课程',
                        style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textSecondary,
                      side: const BorderSide(color: borderColor),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(radiusMd)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (conflicts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: conflicts.map((cid) {
                  final cname = courseNameCache[cid];
                  return Tooltip(
                    richMessage: cname != null
                        ? TextSpan(
                            children: [
                              TextSpan(
                                  text: cname,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13)),
                              const TextSpan(text: '\n'),
                              TextSpan(
                                  text: cid,
                                  style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11.5)),
                            ],
                          )
                        : TextSpan(text: cid),
                    child: Container(
                      padding: const EdgeInsets.only(
                          left: 7, right: 2, top: 4, bottom: 4),
                      decoration: BoxDecoration(
                        color: dangerColor.withAlpha(15),
                        borderRadius: BorderRadius.circular(radiusSm),
                        border: Border.all(color: dangerColor.withAlpha(40)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(cid,
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'monospace',
                                  color: dangerColor)),
                          const SizedBox(width: 2),
                          InkWell(
                            borderRadius: BorderRadius.circular(4),
                            onTap: () => onRemoveConflict(i, cid),
                            child: const Padding(
                              padding: EdgeInsets.all(3),
                              child: Icon(Icons.close_rounded,
                                  size: 13, color: dangerColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
