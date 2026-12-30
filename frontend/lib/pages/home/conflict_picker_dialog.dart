import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';

class ConflictPickerDialog extends StatefulWidget {
  final ApiService api;

  const ConflictPickerDialog({super.key, required this.api});

  @override
  State<ConflictPickerDialog> createState() => _ConflictPickerDialogState();
}

class _ConflictPickerDialogState extends State<ConflictPickerDialog> {
  final _ctl = TextEditingController();
  List<dynamic> _results = [];
  bool _loading = false;
  bool _searched = false;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final kw = _ctl.text.trim();
    setState(() {
      _loading = true;
      _searched = true;
    });
    try {
      final result = await widget.api.queryCourses('all', keyword: kw);
      if (!mounted) return;
      setState(() {
        _results = (result['courses'] as List?) ?? [];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusXl)),
      child: Container(
        width: 520,
        constraints: const BoxConstraints(maxHeight: 540),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Text('搜索冲突课程',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: textPrimary)),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 22),
                  splashRadius: 16,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: '输入课程名称或教师名搜索...',
                      prefixIcon: Icon(Icons.search_rounded,
                          size: 20, color: textMuted),
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _loading ? null : _search,
                  style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 14)),
                  child: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('搜索'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.edit_note_rounded,
                    size: 16, color: textMuted),
                const SizedBox(width: 6),
                const Text('或直接输入班号:',
                    style: TextStyle(fontSize: 12, color: textMuted)),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 34,
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: '粘贴课程班编号',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                      ),
                      style: const TextStyle(
                          fontSize: 12, fontFamily: 'monospace'),
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty) {
                          Navigator.pop(context, v.trim());
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              )
            else if (_searched && _results.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.search_off_rounded,
                        size: 40, color: textMuted.withAlpha(80)),
                    const SizedBox(height: 8),
                    const Text('未找到匹配课程',
                        style: TextStyle(fontSize: 13, color: textMuted)),
                  ],
                ),
              )
            else if (_results.isNotEmpty)
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _results.length,
                  itemBuilder: (_, i) {
                    final item = _results[i];
                    final cid = (item['teachingClassId'] ?? '').toString();
                    final cname = (item['courseName'] ?? '').toString();
                    final cteacher = (item['teacherName'] ?? '').toString();
                    final cplace = (item['teachingPlace'] ?? '').toString();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: surfaceSecondary,
                        borderRadius: BorderRadius.circular(radiusMd),
                        border: Border.all(color: borderLight),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(radiusMd),
                        onTap: () => Navigator.pop(context, cid),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(cname,
                                        style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: textPrimary)),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(cteacher,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  color: textMuted)),
                                        ),
                                        if (cplace.isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(cplace,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color: textMuted)),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(cid,
                                        style: const TextStyle(
                                            fontSize: 11,
                                            fontFamily: 'monospace',
                                            color: textSecondary)),
                                  ],
                                ),
                              ),
                              const Icon(Icons.add_circle_outline_rounded,
                                  size: 22, color: primaryColor),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
