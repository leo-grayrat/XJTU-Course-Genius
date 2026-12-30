import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/course.dart';

/// Thrown when the backend session has expired and auto-re-login failed.
class SessionExpiredException implements Exception {
  @override
  String toString() => '会话已过期，请重新登录';
}

class ApiService {
  static const _defaultPort = 18720;

  String _baseUrl = 'http://127.0.0.1:$_defaultPort/api';

  String get baseUrl => _baseUrl;

  final http.Client _client = http.Client();
  static const _requestTimeout = Duration(seconds: 20);

  void dispose() {
    _client.close();
  }

  // ── Port discovery ──

  static String get _configDir {
    if (Platform.isWindows) {
      final appdata = Platform.environment['APPDATA'] ??
          '${Platform.environment['USERPROFILE']}\\AppData\\Roaming';
      return '$appdata\\xjtu-genius';
    } else if (Platform.isMacOS) {
      return '${Platform.environment['HOME']}/Library/Application Support/xjtu-genius';
    } else {
      final xdg = Platform.environment['XDG_CONFIG_HOME'] ??
          '${Platform.environment['HOME']}/.config';
      return '$xdg/xjtu-genius';
    }
  }

  /// Connect directly to a backend at the given port.
  void connectPort(int port) {
    _baseUrl = 'http://127.0.0.1:$port/api';
  }

  /// Auto-discover backend: first try known port, then scan.
  /// Use [connectPort] if you already know the backend's port.
  Future<String> discover() async {
    // 1) Try reading port file written by backend (shared file, last write wins)
    try {
      final portFile = File('$_configDir${Platform.pathSeparator}port');
      if (await portFile.exists()) {
        final port = (await portFile.readAsString()).trim();
        if (port.isNotEmpty) {
          final url = 'http://127.0.0.1:$port/api';
          if (await _ping(url)) {
            _baseUrl = url;
            return _baseUrl;
          }
        }
      }
    } catch (_) {}

    // 2) Try default port and nearby ports
    for (var p = _defaultPort; p < _defaultPort + 30; p++) {
      final url = 'http://127.0.0.1:$p/api';
      if (await _ping(url)) {
        _baseUrl = url;
        return _baseUrl;
      }
    }

    // 3) Keep current URL (user may configure later)
    return _baseUrl;
  }

  Future<bool> _ping(String url) async {
    try {
      final resp = await http
          .get(Uri.parse('$url/session/check'))
          .timeout(const Duration(milliseconds: 800));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Set a custom backend URL (e.g. for remote servers)
  void setBaseUrl(String url) {
    _baseUrl = url.endsWith('/api') ? url : '$url/api';
  }

  // ── HTTP helpers ──

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    http.Response resp;
    final headers = {'Content-Type': 'application/json'};

    try {
      switch (method) {
        case 'GET':
          resp = await _client
              .get(uri, headers: headers)
              .timeout(_requestTimeout);
          break;
        case 'POST':
          resp = await _client
              .post(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(_requestTimeout);
          break;
        default:
          throw Exception('Unknown method $method');
      }
    } on SocketException {
      throw Exception('无法连接本地后端服务，请重启应用');
    } on HttpException {
      throw Exception('网络请求异常，请重试');
    } on Exception catch (e) {
      if (e.toString().contains('TimeoutException')) {
        throw Exception('请求超时，请检查网络连接');
      }
      rethrow;
    }

    if (resp.statusCode >= 400) {
      try {
        final err = jsonDecode(resp.body);
        final msg = (err is Map ? err['error'] : null)?.toString() ?? '请求失败';
        if (msg.contains('会话已过期')) {
          throw SessionExpiredException();
        }
        throw Exception(msg);
      } catch (e) {
        if (e is SessionExpiredException || e.toString().contains('会话')) rethrow;
        throw Exception('服务器错误 (${resp.statusCode})');
      }
    }

    try {
      return jsonDecode(resp.body);
    } catch (_) {
      throw Exception('服务器返回异常数据');
    }
  }

  // ── Login & MFA ──

  Future<Map<String, dynamic>> login(String account, String password, {String captcha = ''}) async {
    final data = await _request('POST', '/login', body: {'account': account, 'password': password, 'captcha': captcha});
    return data as Map<String, dynamic>;
  }

  Future<List<int>> getCaptchaImage() async {
    final uri = Uri.parse('$_baseUrl/captcha');
    final resp = await _client.get(uri);
    if (resp.statusCode == 200) {
      return resp.bodyBytes.toList();
    }
    throw Exception('获取验证码失败');
  }

  Future<Map<String, dynamic>> mfaInit(String method) async {
    final data = await _request('POST', '/mfa/init', body: {'method': method});
    return data as Map<String, dynamic>;
  }

  Future<void> mfaSend() => _request('POST', '/mfa/send');

  Future<Map<String, dynamic>> mfaVerify(String code) async {
    final data = await _request('POST', '/mfa/verify', body: {'code': code});
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> chooseAccount(String accountType) async {
    final data = await _request('POST', '/account/choose', body: {'accountType': accountType});
    return data as Map<String, dynamic>;
  }

  // ── Batches ──

  Future<List<BatchInfo>> getBatches() async {
    final data = await _request('GET', '/batches');
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((j) => BatchInfo.fromJson(Map<String, dynamic>.from(j)))
        .toList();
  }

  Future<Map<String, dynamic>> enterRound(String batchCode) async {
    final data = await _request('POST', '/batches/select', body: {'batchCode': batchCode});
    return data as Map<String, dynamic>;
  }

  // ── Courses ──

  Future<List<dynamic>> getSelectedCourses() async {
    final data = await _request('GET', '/courses/selected');
    return (data is List) ? data : <dynamic>[];
  }

  Future<void> dropCourse(String teachingClassId) =>
      _request('POST', '/courses/drop', body: {'teachingClassId': teachingClassId});

  Future<Map<String, dynamic>> queryCourses(
    String type, {
    String keyword = '',
    bool refresh = false,
  }) async {
    final encodedType = Uri.encodeComponent(type);
    final params = <String>[];
    if (keyword.isNotEmpty) {
      params.add('keyword=${Uri.encodeQueryComponent(keyword)}');
    }
    if (refresh) {
      params.add('refresh=1');
    }
    final qs = params.isNotEmpty ? '?${params.join('&')}' : '';
    final data = await _request('GET', '/courses/query/$encodedType$qs');
    return data is Map<String, dynamic> ? data : <String, dynamic>{'courses': []};
  }

  Future<void> refreshCourseCache() => _request('POST', '/courses/refresh');

  Future<List<CapacityInfo>> checkCapacityBatch(List<String> ids) async {
    final cleaned = ids.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (cleaned.isEmpty) return [];
    final qs = Uri.encodeQueryComponent(cleaned.join(','));
    final data = await _request('GET', '/courses/capacity?ids=$qs');
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => CapacityInfo.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  // ── Selection ──

  Future<void> startSelection() => _request('POST', '/selection/start');
  Future<void> stopSelection() => _request('POST', '/selection/stop');

  Future<SelectionStatus> getSelectionStatus() async {
    final data = await _request('GET', '/selection/status');
    return SelectionStatus.fromJson(data);
  }

  // ── Config ──

  Future<Map<String, dynamic>> getConfig() async {
    final data = await _request('GET', '/config');
    return data as Map<String, dynamic>;
  }

  Future<void> saveConfig(List<List<String>> course, List<List<String>> delcourses) =>
      _request('POST', '/config', body: {'course': course, 'delcourses': delcourses});

  // ── Campus ──

  Future<List<dynamic>> getCampusList() async {
    final data = await _request('GET', '/campus');
    return (data is List) ? data : <dynamic>[];
  }

  Future<void> setCampus(String campus) =>
      _request('POST', '/campus/set', body: {'campus': campus});

  // ── Volunteer slots ──

  Future<List<Map<String, String>>> getVolunteerSlots() async {
    final data = await _request('GET', '/volunteer/slots');
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map<Map<String, String>>((e) => {
              'grade': e['grade']?.toString() ?? '',
              'name': e['name']?.toString() ?? '',
            })
        .toList();
  }

  /// Ask server which volunteer slots this specific course can go into
  Future<List<String>> checkVolunteerSlots(String courseId, String classType, String campus) async {
    final qs = 'courseId=${Uri.encodeQueryComponent(courseId)}'
        '&classType=${Uri.encodeQueryComponent(classType)}'
        '&campus=${Uri.encodeQueryComponent(campus)}';
    final data = await _request('GET', '/volunteer/check-slots?$qs');
    if (data is! List) return [];
    return data.map<String>((e) => e.toString()).toList();
  }

  // ── Settings & Meta ──

  Future<AppSettings> getSettings() async {
    final data = await _request('GET', '/settings');
    if (data is Map<String, dynamic>) {
      return AppSettings.fromJson(data);
    }
    return const AppSettings();
  }

  Future<AppSettings> saveSettings(AppSettings settings) async {
    final data = await _request('POST', '/settings', body: settings.toJson());
    if (data is Map<String, dynamic>) {
      return AppSettings.fromJson(data);
    }
    return settings;
  }

  Future<BackendMeta> getMeta() async {
    final data = await _request('GET', '/meta');
    if (data is Map<String, dynamic>) {
      return BackendMeta.fromJson(data);
    }
    return const BackendMeta();
  }

  // ── Session ──

  Future<bool> checkSession() async {
    final data = await _request('GET', '/session/check');
    return data is Map ? (data['alive'] == true) : false;
  }

  Future<void> relogin() => _request('POST', '/relogin');

  Future<void> logout() => _request('POST', '/logout');
}
