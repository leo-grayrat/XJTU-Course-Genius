import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum SidebarItem {
  selected,
  timetable,
  tjkc,
  fankc,
  fawkc,
  xgxk,
  tykc,
  selection,
  config,
  settings,
}

class Sidebar extends StatefulWidget {
  final SidebarItem selected;
  final String campus;
  final List<DropdownMenuItem<String>> campusItems;
  final ValueChanged<SidebarItem> onItemSelected;
  final ValueChanged<String> onCampusChanged;
  final List<String> campusNames;
  final bool collapsed;

  const Sidebar({
    super.key,
    required this.selected,
    required this.campus,
    required this.campusItems,
    required this.campusNames,
    required this.onItemSelected,
    required this.onCampusChanged,
    this.collapsed = false,
  });

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  @override
  Widget build(BuildContext context) {
    if (widget.collapsed) return const SizedBox.shrink();
    return Container(
      width: 220,
      decoration: const BoxDecoration(
        color: surfaceColor,
        border: Border(right: BorderSide(color: borderColor, width: 0.5)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          _buildSection('课程浏览', [
            _item(SidebarItem.selected, '已选课程', Icons.checklist_rounded, primaryColor),
            _item(SidebarItem.timetable, '我的课表', Icons.calendar_view_week_rounded, primaryColor),
            _item(SidebarItem.tjkc, '主修推荐', Icons.auto_awesome, primaryColor),
            _item(SidebarItem.fankc, '方案内', Icons.swap_horiz_rounded, successColor),
            _item(SidebarItem.fawkc, '方案外', Icons.open_in_new_rounded, warningColor),
            _item(SidebarItem.xgxk, '基础通识', Icons.public_rounded, accentPurple),
            _item(SidebarItem.tykc, '体育', Icons.fitness_center_rounded, accentTeal),
          ]),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Divider(),
          ),
          const SizedBox(height: 8),
          _buildSection('操作', [
            _item(SidebarItem.selection, '选课控制', Icons.rocket_launch_rounded, accentPink),
            _item(SidebarItem.config, '抢课清单', Icons.tune_rounded, textSecondary),
            _item(SidebarItem.settings, '设置', Icons.settings_outlined, textSecondary),
          ]),
          const Spacer(),
          _buildCampusChip(),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(title,
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: textMuted,
                  letterSpacing: 1.2)),
        ),
        ...items,
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _item(SidebarItem item, String label, IconData icon, Color accent) {
    final active = widget.selected == item;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
      child: Material(
        color: active ? accent.withAlpha(20) : Colors.transparent,
        borderRadius: BorderRadius.circular(radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(radiusMd),
          onTap: () => widget.onItemSelected(item),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: active
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(radiusMd),
                    border: Border(left: BorderSide(color: accent, width: 3)),
                  )
                : null,
            child: Row(
              children: [
                Icon(icon,
                    size: 19,
                    color: active ? accent : textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                        color: active ? textPrimary : textSecondary,
                      )),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCampusChip() {
    String currentName = '选择校区';
    for (int i = 0; i < widget.campusItems.length && i < widget.campusNames.length; i++) {
      if (widget.campusItems[i].value == widget.campus) {
        currentName = widget.campusNames[i];
        break;
      }
    }

    const labelStrut = StrutStyle(
      fontSize: 12.5,
      height: 1.15,
      forceStrutHeight: true,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: PopupMenuButton<String>(
        tooltip: '切换校区',
        offset: const Offset(0, -8),
        color: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: const BorderSide(color: borderColor, width: 0.5),
        ),
        onSelected: (v) => widget.onCampusChanged(v),
        itemBuilder: (ctx) {
          final entries = <PopupMenuEntry<String>>[];
          for (int i = 0; i < widget.campusItems.length; i++) {
            final value = widget.campusItems[i].value;
            if (value == null) continue;
            final name = i < widget.campusNames.length
                ? widget.campusNames[i]
                : value;
            final isSelected = value == widget.campus;
            entries.add(
              PopupMenuItem<String>(
                value: value,
                height: 40,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      size: 16,
                      color: isSelected ? primaryColor : textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        strutStyle: labelStrut,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected ? primaryColor : textPrimary,
                        ),
                      ),
                    ),
                    if (isSelected)
                      const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: primaryColor,
                      ),
                  ],
                ),
              ),
            );
          }
          return entries;
        },
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: surfaceSecondary,
            borderRadius: BorderRadius.circular(radiusMd),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                Icons.location_on_rounded,
                size: 16,
                color: textMuted,
              ),
              const SizedBox(width: 6),
              const Text(
                '校区',
                strutStyle: labelStrut,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  currentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  strutStyle: labelStrut,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.expand_more_rounded,
                size: 16,
                color: textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
