import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../models/course.dart';
import '../services/api_service.dart';
import '../services/ime_service.dart';
import '../theme/app_theme.dart';
import '../utils/schedule_conflict.dart';
import '../widgets/sidebar.dart';
import '../widgets/window_bar.dart';
import 'home/config_panel.dart';
import 'home/conflict_picker_dialog.dart';
import 'home/course_browser_panel.dart';
import 'home/course_detail_dialog.dart';
import 'home/selection_control_panel.dart';
import 'home/settings_panel.dart';
import 'home/timetable_panel.dart';
import 'round_page.dart';

class HomePage extends StatefulWidget {
  final ApiService api;
  final String initialCampus;
  const HomePage({super.key, required this.api, this.initialCampus = ''});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late ApiService api;

  SidebarItem _currentItem = SidebarItem.selected;
  String _currentView = 'selected';
  String _keyword = '';
  final _keywordCtl = TextEditingController();
  final Map<String, String> _tabKeywords = {};
  final _logScrollCtl = ScrollController();
  int _lastLogCount = 0;

  bool _loading = false;
  bool _refreshingCapacity = false;
  List<dynamic> _tableData = [];
  List<Map<String, dynamic>> _selectedCourses = [];
  final Map<String, CapacityInfo> _capacityMap = {};
  final Map<String, Map<String, dynamic>> _courseDetailCache = {};

  List<dynamic> _campusList = [];
  String _currentCampus = '';
  List<Map<String, String>> _volunteerSlots = [];

  List<List<String>> _wishList = [];
  List<List<String>> _delCourses = [];

  AppSettings _settings = const AppSettings();
  BackendMeta _meta = const BackendMeta();

  SelectionStatus? _selStatus;
  Timer? _statusTimer;
  bool _selecting = false;

  bool _sidebarCollapsed = false;

  final Map<String, String> _courseNameCache = {};

  Timer? _sessionTimer;
  bool _sessionDead = false;

  @override
  void initState() {
    super.initState();
    api = widget.api;
    _currentCampus = widget.initialCampus;
    _loadConfig();
    _loadSettingsAndMeta();
    _loadCampus();
    _loadCourseData('selected');
    _loadVolunteerSlots();
    _startSessionMonitor();
  }

  void _startSessionMonitor() {
    _sessionTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      try {
        final alive = await api.checkSession();
        if (!alive && mounted && !_sessionDead) {
          setState(() => _sessionDead = true);
          final ok =
              await api.relogin().then((_) => true).catchError((_) => false);
          if (ok) {
            if (mounted) {
              setState(() => _sessionDead = false);
              _loadCourseData(_currentView);
            }
          } else {
            if (mounted) redirectToLogin();
          }
        }
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _keywordCtl.dispose();
    _logScrollCtl.dispose();
    _statusTimer?.cancel();
    _sessionTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSettingsAndMeta() async {
    try {
      final s = await api.getSettings();
      await ImeService.setEnabled(s.autoImeSwitch);
      if (mounted) setState(() => _settings = s);
    } catch (_) {}
    try {
      final m = await api.getMeta();
      if (mounted) setState(() => _meta = m);
    } catch (_) {}
  }

  Future<void> _saveSettings(AppSettings s) async {
    try {
      final saved = await api.saveSettings(s);
      await ImeService.setEnabled(saved.autoImeSwitch);
      if (mounted) setState(() => _settings = saved);
      _showSuccess('设置已保存');
    } catch (e) {
      _handleApiError(e);
    }
  }

  Future<void> _loadConfig() async {
    try {
      final cfg = await api.getConfig();
      if (!mounted) return;
      setState(() {
        _wishList = List<List<String>>.from(
            (cfg['course'] as List?)?.map((e) => List<String>.from(e)) ?? []);
        _delCourses = List<List<String>>.from(
            (cfg['delcourses'] as List?)?.map((e) => List<String>.from(e)) ??
                []);
      });
    } catch (_) {}
  }

  Future<void> _saveConfig() async {
    await api.saveConfig(_wishList, _delCourses);
    _showSuccess('配置已保存');
  }

  Future<void> _loadCampus() async {
    try {
      final list = await api.getCampusList();
      if (mounted) setState(() => _campusList = list);
    } catch (_) {}
  }

  Future<void> _loadVolunteerSlots() async {
    try {
      final slots = await api.getVolunteerSlots();
      if (mounted) setState(() => _volunteerSlots = slots);
    } catch (_) {}
  }

  Future<void> _loadCourseData(String view, {bool refresh = false}) async {
    setState(() => _loading = true);
    try {
      List<dynamic> data;
      if (view == 'selected') {
        data = await api.getSelectedCourses();
      } else {
        final result =
            await api.queryCourses(view, keyword: _keyword, refresh: refresh);
        data = (result['courses'] as List?) ?? [];
      }
      if (!mounted) return;
      final parsedSelected = <Map<String, dynamic>>[];
      for (final c in data) {
        if (c is Map) {
          final m = Map<String, dynamic>.from(c);
          final cid = (m['teachingClassId'] ?? '').toString();
          final cname = (m['courseName'] ?? '').toString();
          if (cid.isNotEmpty) {
            _courseDetailCache[cid] = m;
            if (cname.isNotEmpty) _courseNameCache[cid] = cname;
          }
          if (view == 'selected') {
            parsedSelected.add(m);
          }
        }
      }
      setState(() {
        _tableData = data;
        if (view == 'selected') {
          _selectedCourses = parsedSelected;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _handleApiError(e);
    }
  }

  Future<void> _refreshCapacities(List<String> ids) async {
    if (ids.isEmpty) return;
    setState(() => _refreshingCapacity = true);
    try {
      final infos = await api.checkCapacityBatch(ids);
      if (!mounted) return;
      setState(() {
        for (final info in infos) {
          _capacityMap[info.teachingClassId] = info;
        }
        _refreshingCapacity = false;
      });
      _showSuccess('已刷新 ${infos.length} 门课程人数');
    } catch (e) {
      if (mounted) setState(() => _refreshingCapacity = false);
      _handleApiError(e);
    }
  }

  Future<CapacityInfo?> _refreshSingleCapacity(String id) async {
    if (id.isEmpty) return null;
    try {
      final infos = await api.checkCapacityBatch([id]);
      if (infos.isEmpty) return null;
      final info = infos.first;
      if (mounted) {
        setState(() => _capacityMap[info.teachingClassId] = info);
      }
      return info;
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>> _buildWishCourseMaps() {
    final result = <Map<String, dynamic>>[];
    for (final w in _wishList) {
      if (w.isEmpty) continue;
      final id = w[0];
      final cached = _courseDetailCache[id];
      if (cached != null) {
        result.add(cached);
      } else {
        result.add({
          'teachingClassId': id,
          'courseName': w.length > 1 ? w[1] : id,
          'teacherName': w.length > 2 ? w[2] : '',
          'teachingPlace': w.length > 3 ? w[3] : '',
          'classType': w.length > 4 ? w[4] : '',
          'campus': w.length > 5 ? w[5] : '',
        });
      }
    }
    return result;
  }

  Future<void> _addToWishList(Map<String, dynamic> item) async {
    String? cv;
    bool dialogShown = false;
    if (_volunteerSlots.isNotEmpty) {
      try {
        final courseId = (item['teachingClassId'] ?? '').toString();
        final classType = (item['classType'] ?? _currentView).toString();
        final allowedSlots =
            await api.checkVolunteerSlots(courseId, classType, _currentCampus);
        if (!mounted) return;
        final available = _volunteerSlots
            .where((s) => allowedSlots.contains(s['grade']))
            .toList();

        dialogShown = true;
        cv = await showDialog<String>(
          context: context,
          builder: (ctx) => Dialog(
            backgroundColor: surfaceColor,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radiusLg)),
            child: SizedBox(
              width: 200,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Row(children: [
                        Icon(Icons.flag_rounded, size: 17, color: primaryColor),
                        SizedBox(width: 8),
                        Text('选择志愿',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: textPrimary)),
                      ]),
                    ),
                    const SizedBox(height: 4),
                    if (available.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('无可选志愿槽位',
                            style: TextStyle(color: textMuted)),
                      )
                    else
                      ...available.map((s) => InkWell(
                            onTap: () => Navigator.pop(ctx, s['grade']),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              child: Row(children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: primaryColor.withAlpha(20),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Center(
                                      child: Text(s['grade'] ?? '?',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: primaryColor))),
                                ),
                                const SizedBox(width: 8),
                                Text(s['name'] ?? '',
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: textPrimary)),
                              ]),
                            ),
                          )),
                  ],
                ),
              ),
            ),
          ),
        );
      } catch (_) {}
    }

    if (dialogShown && cv == null) return;

    final id = (item['teachingClassId'] ?? '').toString();
    if (id.isNotEmpty) {
      _courseDetailCache[id] = item;
    }
    final entry = [
      id,
      (item['courseName'] ?? '').toString(),
      (item['teacherName'] ?? '').toString(),
      (item['teachingPlace'] ?? '').toString(),
      (item['classType'] ?? _currentView).toString(),
      (item['campus']?.toString().isNotEmpty == true)
          ? item['campus'].toString()
          : _currentCampus,
      cv ?? '',
    ];
    if (_wishList.any((e) => e.isNotEmpty && e[0] == entry[0])) {
      _showError('已在抢课列表中');
      return;
    }
    setState(() {
      _wishList.add(entry);
      _delCourses.add([]);
    });
    await _saveConfig();
  }

  Future<void> _removeWishItem(int idx) async {
    setState(() {
      _wishList.removeAt(idx);
      _delCourses.removeAt(idx);
    });
    await _saveConfig();
  }

  void _addConflictCourse(int wishIdx, String courseId) {
    if (courseId.isEmpty || wishIdx >= _delCourses.length) return;
    setState(() {
      _delCourses[wishIdx].add(courseId);
      _delCourses[wishIdx] = _delCourses[wishIdx].toSet().toList();
    });
    _saveConfig();
  }

  Future<void> _removeConflictCourse(int wishIdx, String courseId) async {
    if (wishIdx >= _delCourses.length) return;
    setState(() => _delCourses[wishIdx].remove(courseId));
    await _saveConfig();
  }

  Future<void> _toggleSelection() async {
    if (_selecting) {
      await api.stopSelection();
      _statusTimer?.cancel();
      setState(() => _selecting = false);
    } else {
      await api.startSelection();
      setState(() => _selecting = true);
      _pollStatus();
    }
  }

  void _pollStatus() {
    _statusTimer?.cancel();
    _statusTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      try {
        final s = await api.getSelectionStatus();
        if (!mounted) return;
        setState(() {
          _selStatus = s;
          if (!s.running) {
            _selecting = false;
            _statusTimer?.cancel();
          }
        });
        if (s.log.length != _lastLogCount) {
          _lastLogCount = s.log.length;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_logScrollCtl.hasClients) {
              _logScrollCtl.jumpTo(_logScrollCtl.position.maxScrollExtent);
            }
          });
        }
      } catch (_) {}
    });
  }

  Future<void> _setCampus(String code) async {
    _currentCampus = code;
    await api.setCampus(code);
    if (mounted) setState(() {});
    if (_currentItem != SidebarItem.selection &&
        _currentItem != SidebarItem.config &&
        _currentItem != SidebarItem.settings &&
        _currentItem != SidebarItem.timetable) {
      _loadCourseData(_currentView);
    }
  }

  void _onSidebarItem(SidebarItem item) {
    if (_currentView != 'selected') {
      _tabKeywords[_currentView] = _keyword;
    }
    setState(() => _currentItem = item);
    switch (item) {
      case SidebarItem.selected:
        _currentView = 'selected';
      case SidebarItem.timetable:
        _loadCourseData('selected');
        return;
      case SidebarItem.tjkc:
        _currentView = 'TJKC';
      case SidebarItem.fankc:
        _currentView = 'FANKC';
      case SidebarItem.fawkc:
        _currentView = 'FAWKC';
      case SidebarItem.xgxk:
        _currentView = 'XGXK';
      case SidebarItem.tykc:
        _currentView = 'TYKC';
      case SidebarItem.selection:
      case SidebarItem.config:
        return;
      case SidebarItem.settings:
        _loadSettingsAndMeta();
        return;
    }
    final savedKw = _tabKeywords[_currentView] ?? '';
    _keyword = savedKw;
    _keywordCtl.text = savedKw;
    _loadCourseData(_currentView);
    if (_volunteerSlots.isEmpty) _loadVolunteerSlots();
  }

  Future<void> _switchRound() async {
    if (_selecting) {
      await api.stopSelection();
      _statusTimer?.cancel();
      if (mounted) setState(() => _selecting = false);
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => RoundPage(api: api, campus: _currentCampus),
      ),
    );
  }

  Future<void> _refreshAllCache() async {
    try {
      await api.refreshCourseCache();
      _showSuccess('课程缓存已清除');
      if (_currentItem != SidebarItem.selection &&
          _currentItem != SidebarItem.config &&
          _currentItem != SidebarItem.settings) {
        _loadCourseData(_currentView, refresh: true);
      }
    } catch (e) {
      _handleApiError(e);
    }
  }

  Future<void> _manualRelogin() async {
    try {
      await api.relogin();
      _showSuccess('会话重新登录成功');
      _loadSettingsAndMeta();
    } catch (e) {
      _handleApiError(e);
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('确定要退出当前账号并返回登录页吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: dangerColor),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _statusTimer?.cancel();
    _sessionTimer?.cancel();
    try {
      await api.logout();
    } catch (_) {}
    redirectToLogin();
  }

  void _showSuccess(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        duration: const Duration(seconds: 2),
        backgroundColor: successColor,
      ),
    );
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: dangerColor,
      ),
    );
  }

  void _handleApiError(Object e) {
    if (e is SessionExpiredException) {
      redirectToLogin();
      return;
    }
    _showError(e.toString().replaceFirst('Exception: ', ''));
  }

  KeyEventResult _handleGlobalKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    final primaryFocus = FocusManager.instance.primaryFocus;
    final inTextField = primaryFocus?.context?.widget is EditableText ||
        primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() !=
            null;

    if (ctrl && !inTextField && event.logicalKey == LogicalKeyboardKey.keyB) {
      _toggleSelection();
      return KeyEventResult.handled;
    }
    if (ctrl && event.logicalKey == LogicalKeyboardKey.keyS) {
      _saveConfig();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.f5) {
      if (_currentItem != SidebarItem.selection &&
          _currentItem != SidebarItem.config &&
          _currentItem != SidebarItem.settings) {
        _loadCourseData(_currentView, refresh: true);
      }
      return KeyEventResult.handled;
    }
    if (ctrl && !inTextField) {
      final digits = {
        LogicalKeyboardKey.digit1: SidebarItem.selected,
        LogicalKeyboardKey.digit2: SidebarItem.tjkc,
        LogicalKeyboardKey.digit3: SidebarItem.fankc,
        LogicalKeyboardKey.digit4: SidebarItem.fawkc,
        LogicalKeyboardKey.digit5: SidebarItem.xgxk,
        LogicalKeyboardKey.digit6: SidebarItem.tykc,
      };
      if (digits.containsKey(event.logicalKey)) {
        _onSidebarItem(digits[event.logicalKey]!);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  Future<void> _showConflictPicker(int wishIdx) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => ConflictPickerDialog(api: api),
    );
    if (result != null && mounted) {
      _addConflictCourse(wishIdx, result);
    }
  }

  Future<void> _confirmDropCourse(Map<String, dynamic> item) async {
    final name = (item['courseName'] ?? '').toString();
    final id = (item['teachingClassId'] ?? '').toString();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认退课'),
        content: Text('确定要退选「$name」($id) 吗？\n此操作不可撤销。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: dangerColor),
            child: const Text('确认退课'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await api.dropCourse(id);
      _showSuccess('退课成功');
      _loadCourseData('selected');
    } catch (e) {
      if (e is SessionExpiredException) {
        redirectToLogin();
        return;
      }
      _showError('退课失败: ${e.toString().replaceFirst("Exception: ", "")}');
    }
  }

  void _showDeleteConfirm(int i, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移除抢课项'),
        content: Text('确定要将「$name」从抢课列表中移除吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _removeWishItem(i);
            },
            style: FilledButton.styleFrom(backgroundColor: dangerColor),
            child: const Text('移除'),
          ),
        ],
      ),
    );
  }

  void _openCourseDetail(Map<String, dynamic> item, {bool showAdd = true}) {
    final id = (item['teachingClassId'] ?? '').toString();
    final conflicts = showAdd
        ? findScheduleConflicts(item, _selectedCourses)
        : const <ScheduleConflictMatch>[];
    showCourseDetailDialog(
      context: context,
      item: item,
      showAddButton: showAdd,
      liveCapacity: _capacityMap[id],
      conflicts: conflicts,
      onRefreshCapacity: id.isEmpty ? null : () => _refreshSingleCapacity(id),
      onAddToWishList: showAdd ? () => _addToWishList(item) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: _handleGlobalKey,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Column(
          children: [
            WindowBar(
              leading: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      _sidebarCollapsed
                          ? Icons.menu_rounded
                          : Icons.menu_open_rounded,
                      size: 20,
                    ),
                    onPressed: () =>
                        setState(() => _sidebarCollapsed = !_sidebarCollapsed),
                  ),
                  const Text('XJTU Course Genius',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textPrimary)),
                  if (_selecting)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: primaryColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 10,
                              height: 10,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            ),
                            SizedBox(width: 6),
                            Text('抢课中',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  Sidebar(
                    selected: _currentItem,
                    campus: _currentCampus,
                    collapsed: _sidebarCollapsed,
                    campusItems: _campusList
                        .map<DropdownMenuItem<String>>((c) =>
                            DropdownMenuItem<String>(
                              value: c['code']?.toString() ?? '',
                              child: Text(c['name']?.toString() ?? ''),
                            ))
                        .toList(),
                    campusNames: _campusList
                        .map<String>((c) => c['name']?.toString() ?? '')
                        .toList(),
                    onItemSelected: _onSidebarItem,
                    onCampusChanged: _setCampus,
                  ),
                  Expanded(child: _buildContent()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    switch (_currentItem) {
      case SidebarItem.timetable:
        return TimetablePanel(
          selectedCourses: _selectedCourses,
          wishCourses: _buildWishCourseMaps(),
          onTapCourse: (item) => _openCourseDetail(
            item,
            showAdd: !_selectedCourses.any(
              (s) =>
                  (s['teachingClassId'] ?? '').toString() ==
                  (item['teachingClassId'] ?? '').toString(),
            ),
          ),
        );
      case SidebarItem.selection:
        return SelectionControlPanel(
          selecting: _selecting,
          status: _selStatus,
          wishList: _wishList,
          logScrollController: _logScrollCtl,
          onToggleSelection: _toggleSelection,
          onCopyLogs: _showSuccess,
        );
      case SidebarItem.config:
        return ConfigPanel(
          wishList: _wishList,
          delCourses: _delCourses,
          volunteerSlots: _volunteerSlots,
          courseNameCache: _courseNameCache,
          onReload: _loadConfig,
          onSave: _saveConfig,
          onConfirmRemove: _showDeleteConfirm,
          onChangeVolunteer: (i, grade) {
            setState(() {
              while (_wishList[i].length <= 6) {
                _wishList[i].add('');
              }
              _wishList[i][6] = grade;
            });
            _saveConfig();
          },
          onPickConflict: _showConflictPicker,
          onRemoveConflict: _removeConflictCourse,
        );
      case SidebarItem.settings:
        return SettingsPanel(
          settings: _settings,
          meta: _meta,
          onSaveSettings: _saveSettings,
          onSwitchRound: _switchRound,
          onRefreshCache: _refreshAllCache,
          onRelogin: _manualRelogin,
          onLogout: _logout,
          onCopied: _showSuccess,
        );
      default:
        return CourseBrowserPanel(
          currentView: _currentView,
          keywordController: _keywordCtl,
          loading: _loading,
          refreshingCapacity: _refreshingCapacity,
          tableData: _tableData,
          selectedCourses: _selectedCourses,
          capacityMap: _capacityMap,
          wishList: _wishList,
          volunteerSlots: _volunteerSlots,
          onKeywordChanged: (v) => _keyword = v,
          onSearch: () => _loadCourseData(_currentView),
          onForceRefresh: () => _loadCourseData(_currentView, refresh: true),
          onRefreshCapacities: _refreshCapacities,
          onTapCourse: (item) => _openCourseDetail(
            item,
            showAdd: _currentView != 'selected',
          ),
          onAddToWishList: _addToWishList,
          onDropCourse: _confirmDropCourse,
        );
    }
  }
}
