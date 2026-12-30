import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/course.dart';
import '../../theme/app_theme.dart';

class SelectionControlPanel extends StatelessWidget {
  final bool selecting;
  final SelectionStatus? status;
  final List<List<String>> wishList;
  final ScrollController logScrollController;
  final VoidCallback onToggleSelection;
  final ValueChanged<String> onCopyLogs;

  const SelectionControlPanel({
    super.key,
    required this.selecting,
    required this.status,
    required this.wishList,
    required this.logScrollController,
    required this.onToggleSelection,
    required this.onCopyLogs,
  });

  @override
  Widget build(BuildContext context) {
    final s = status;
    final total = wishList.isNotEmpty ? wishList.length : (s?.totalCourse ?? 0);
    final progress = s?.progress ?? 0;
    final doneCount = total > 0 ? progress.clamp(0, total) : 0;
    final ratio = total > 0 ? doneCount / total : 0.0;
    final logs = _buildLogs(s);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(radiusLg),
              border: Border.all(color: borderColor),
              boxShadow: shadowSm(Colors.black),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: selecting
                            ? primaryColor.withAlpha(24)
                            : surfaceSecondary,
                      ),
                      child: Icon(
                        selecting
                            ? Icons.sync_rounded
                            : Icons.rocket_launch_rounded,
                        size: 22,
                        color: selecting ? primaryColor : textSecondary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selecting
                                ? '抢课进行中...'
                                : (s != null && s.log.isNotEmpty
                                    ? '已停止'
                                    : '准备就绪'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '待抢 $total 门 · 已完成 $doneCount 门 (${(ratio * 100).toInt()}%)',
                            style: const TextStyle(
                                fontSize: 12.5, color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _statChip('$doneCount / $total', '进度'),
                    const SizedBox(width: 12),
                    SizedBox(
                      height: 40,
                      child: FilledButton.icon(
                        onPressed: onToggleSelection,
                        icon: Icon(
                          selecting
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                          size: 20,
                        ),
                        label: Text(
                          selecting ? '停止抢课' : '开始抢课',
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor:
                              selecting ? dangerColor : primaryColor,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                        ),
                      ),
                    ),
                  ],
                ),
                if (s != null) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      backgroundColor: borderColor,
                      valueColor:
                          const AlwaysStoppedAnimation<Color>(successColor),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (wishList.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              constraints: const BoxConstraints(maxHeight: 340),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(radiusLg),
                border: Border.all(color: borderColor),
                boxShadow: shadowSm(Colors.black),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('待抢课程 · $doneCount/$total',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textPrimary)),
                  const SizedBox(height: 10),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: wishList.length,
                      itemBuilder: (_, i) => _buildWishStatusItem(i, s),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (logs.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              constraints: const BoxConstraints(maxHeight: 320),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(radiusLg),
                border: Border.all(color: borderColor),
                boxShadow: shadowSm(Colors.black),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('运行日志',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: textPrimary)),
                      const SizedBox(width: 8),
                      Text('${logs.length} 条',
                          style: const TextStyle(
                              fontSize: 12, color: textMuted)),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          final text = logs.join('\n');
                          Clipboard.setData(ClipboardData(text: text));
                          onCopyLogs('日志已复制');
                        },
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label:
                            const Text('复制全部', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Flexible(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: surfaceSecondary,
                        borderRadius: BorderRadius.circular(radiusSm),
                        border: Border.all(color: borderLight),
                      ),
                      child: SingleChildScrollView(
                        controller: logScrollController,
                        child: SelectableText(
                          logs.join('\n'),
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            fontFamily: 'monospace',
                            color: textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<String> _buildLogs(SelectionStatus? s) {
    if (s == null || wishList.isEmpty) return [];
    if (s.log.isNotEmpty) return s.log;
    return const ['开始抢课'];
  }

  Widget _buildWishStatusItem(int i, SelectionStatus? s) {
    final c = wishList[i];
    final done = s != null && i < s.flags.length && s.flags[i] == 1;
    final active = !done && (s?.running ?? false);
    final borderClr = done
        ? successColor.withAlpha(40)
        : active
            ? primaryColor.withAlpha(50)
            : borderColor;
    final bgClr = done
        ? successColor.withAlpha(25)
        : active
            ? primaryColor.withAlpha(25)
            : surfaceSecondary;
    final statusText = done ? '已抢到 ✓' : (active ? '抢课中...' : '等待中');
    final statusColor =
        done ? successColor : (active ? primaryColor : textMuted);
    final name = c.length > 1 ? c[1] : (c.isNotEmpty ? c[0] : '?');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(radiusMd),
        border: Border.all(color: borderClr, width: active ? 1.5 : 0.5),
        boxShadow: active ? shadowSm(primaryColor) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radiusSm),
              color: bgClr,
            ),
            child: Center(
              child: done
                  ? const Icon(Icons.check_rounded,
                      size: 18, color: successColor)
                  : active
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: primaryColor))
                      : Text('${i + 1}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textMuted)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: done ? textSecondary : textPrimary)),
                const SizedBox(height: 2),
                Text(statusText,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: statusColor)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statChip(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: surfaceSecondary,
        borderRadius: BorderRadius.circular(radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Text(value,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: textPrimary)),
          Text(label,
              style: const TextStyle(fontSize: 11, color: textSecondary)),
        ],
      ),
    );
  }
}
