import 'dart:io' show Platform;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

const _channel = MethodChannel('com.xjtu.genius/ime');

/// Width reserved for the native macOS traffic-light buttons, which are drawn by
/// AppKit over our title bar (the window uses fullSizeContentView).
const double _macTrafficLightsWidth = 78;

class WindowBar extends StatefulWidget {
  final Widget? leading;
  const WindowBar({super.key, this.leading});

  @override
  State<WindowBar> createState() => _WindowBarState();
}

class _WindowBarState extends State<WindowBar> {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    _syncMaximized();
  }

  Future<void> _syncMaximized() async {
    try {
      final res = await _channel.invokeMethod<bool>('isWindowMaximized');
      if (mounted && res != null && res != _maximized) {
        setState(() => _maximized = res);
      }
    } catch (_) {}
  }

  Future<void> _toggleMaximize() async {
    try {
      final res = await _channel.invokeMethod<bool>('windowMaximize');
      if (mounted && res != null) {
        setState(() => _maximized = res);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    // macOS keeps its native close/minimize/zoom buttons, so we neither draw
    // our own nor let content sit underneath them.
    final isMacOS = Platform.isMacOS;

    return Container(
      height: 40,
      decoration: const BoxDecoration(
        color: surfaceColor,
        border: Border(
          bottom: BorderSide(color: borderColor, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          if (isMacOS) const SizedBox(width: _macTrafficLightsWidth),
          if (widget.leading != null) widget.leading!,
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onDoubleTap: _toggleMaximize,
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (event) {
                  if (event.buttons == kPrimaryMouseButton) {
                    _channel.invokeMethod('windowDrag');
                  }
                },
                child: const SizedBox.expand(),
              ),
            ),
          ),
          if (!isMacOS) ...[
            _WinBtn(
              icon: Icons.remove_rounded,
              tooltip: '最小化',
              onTap: () => _channel.invokeMethod('windowMinimize'),
            ),
            _WinBtn(
              icon: _maximized
                  ? Icons.filter_none_rounded
                  : Icons.crop_square_rounded,
              iconSize: _maximized ? 13 : 15,
              tooltip: _maximized ? '还原' : '最大化',
              onTap: _toggleMaximize,
            ),
            _WinBtn(
              icon: Icons.close_rounded,
              tooltip: '关闭',
              isClose: true,
              onTap: () => _channel.invokeMethod('windowClose'),
            ),
          ],
        ],
      ),
    );
  }
}

class _WinBtn extends StatefulWidget {
  final IconData icon;
  final double iconSize;
  final String tooltip;
  final VoidCallback onTap;
  final bool isClose;

  const _WinBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconSize = 16,
    this.isClose = false,
  });

  @override
  State<_WinBtn> createState() => _WinBtnState();
}

class _WinBtnState extends State<_WinBtn> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final bg = _hovering
        ? (widget.isClose ? dangerColor : surfaceSecondary)
        : Colors.transparent;
    final fg = _hovering && widget.isClose ? Colors.white : textSecondary;

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            width: 46,
            height: 40,
            color: bg,
            alignment: Alignment.center,
            child: Icon(widget.icon, size: widget.iconSize, color: fg),
          ),
        ),
      ),
    );
  }
}
