import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/course.dart';
import '../../theme/app_theme.dart';

class SettingsPanel extends StatefulWidget {
  final AppSettings settings;
  final BackendMeta meta;
  final ValueChanged<AppSettings> onSaveSettings;
  final VoidCallback onSwitchRound;
  final VoidCallback onRefreshCache;
  final VoidCallback onRelogin;
  final VoidCallback onLogout;
  final ValueChanged<String> onCopied;

  const SettingsPanel({
    super.key,
    required this.settings,
    required this.meta,
    required this.onSaveSettings,
    required this.onSwitchRound,
    required this.onRefreshCache,
    required this.onRelogin,
    required this.onLogout,
    required this.onCopied,
  });

  @override
  State<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<SettingsPanel> {
  late double _pollIntervalMs;
  late bool _autoImeSwitch;

  @override
  void initState() {
    super.initState();
    _pollIntervalMs = widget.settings.pollIntervalMs.toDouble().clamp(100, 2000);
    _autoImeSwitch = widget.settings.autoImeSwitch;
  }

  @override
  void didUpdateWidget(covariant SettingsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.pollIntervalMs != widget.settings.pollIntervalMs ||
        oldWidget.settings.autoImeSwitch != widget.settings.autoImeSwitch) {
      _pollIntervalMs =
          widget.settings.pollIntervalMs.toDouble().clamp(100, 2000);
      _autoImeSwitch = widget.settings.autoImeSwitch;
    }
  }

  void _emitSave() {
    widget.onSaveSettings(AppSettings(
      pollIntervalMs: _pollIntervalMs.round(),
      autoImeSwitch: _autoImeSwitch,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '设置',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          _sectionCard(
            title: '抢课与输入法',
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('轮询间隔',
                            style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: textPrimary)),
                        SizedBox(height: 2),
                        Text('较低间隔响应更快，较高间隔可降低服务端限流风险',
                            style:
                                TextStyle(fontSize: 12, color: textSecondary)),
                      ],
                    ),
                  ),
                  Text(
                    '${_pollIntervalMs.round()} ms',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _pollIntervalMs,
                min: 100,
                max: 2000,
                divisions: 19,
                label: '${_pollIntervalMs.round()} ms',
                onChanged: (v) => setState(() => _pollIntervalMs = v),
                onChangeEnd: (_) => _emitSave(),
              ),
              const Divider(height: 20),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('输入框自动切换英文输入法',
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary)),
                subtitle: const Text('在账号、密码和验证码框聚焦时自动切换至英文布局',
                    style: TextStyle(fontSize: 12, color: textSecondary)),
                value: _autoImeSwitch,
                onChanged: (v) {
                  setState(() => _autoImeSwitch = v);
                  _emitSave();
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          _sectionCard(
            title: '账户与会话操作',
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.onSwitchRound,
                    icon: const Icon(Icons.layers_outlined, size: 17),
                    label: const Text('切换选课轮次'),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onRefreshCache,
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('刷新课程缓存'),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onRelogin,
                    icon: const Icon(Icons.sync_rounded, size: 17),
                    label: const Text('重新登录会话'),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onLogout,
                    icon: const Icon(Icons.logout_rounded,
                        size: 17, color: dangerColor),
                    label: const Text('退出登录',
                        style: TextStyle(color: dangerColor)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: dangerColor.withAlpha(120)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          _sectionCard(
            title: '运行信息',
            children: [
              _infoRow('客户端版本',
                  widget.meta.version.isNotEmpty ? 'v${widget.meta.version}' : '未知'),
              _infoRow('当前学号',
                  widget.meta.studentCode.isNotEmpty ? widget.meta.studentCode : '-'),
              _infoRow('当前轮次',
                  widget.meta.batchCode.isNotEmpty ? widget.meta.batchCode : '-'),
              _copyRow('数据目录', widget.meta.dataDir),
              _copyRow('配置文件', widget.meta.configPath),
              _copyRow('日志文件', widget.meta.logPath),
            ],
          ),
          const SizedBox(height: 14),
          _sectionCard(
            title: '快捷键',
            children: const [
              Text('Ctrl + Enter：提交登录\n'
                  'Ctrl + 1~6：切换课程分类（输入框外生效）\n'
                  'Ctrl + B：开始 / 停止抢课（输入框外生效）\n'
                  'Ctrl + S：保存抢课清单\n'
                  'F5：刷新当前视图',
                  style: TextStyle(
                      fontSize: 12.5, height: 1.7, color: textSecondary)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({required String title, required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(radiusLg),
        border: Border.all(color: borderColor),
        boxShadow: shadowSm(Colors.black),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radiusLg),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(label,
                style: const TextStyle(fontSize: 12.5, color: textMuted)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(fontSize: 12.5, color: textPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _copyRow(String label, String value) {
    final text = value.isNotEmpty ? value : '-';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(label,
                style: const TextStyle(fontSize: 12.5, color: textMuted)),
          ),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12, fontFamily: 'monospace', color: textSecondary),
            ),
          ),
          if (value.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.copy_rounded, size: 15, color: textMuted),
              tooltip: '复制路径',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                widget.onCopied('$label路径已复制');
              },
            ),
        ],
      ),
    );
  }
}
