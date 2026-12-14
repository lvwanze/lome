// 本文件已切换到「真实接口模式」
// ignore_for_file: avoid_print
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../models/api_response.dart';
import '../utils/app_constants.dart';

/// 认证服务 - 单例模式
///
/// 对外提供 8 个方法，供 UI 层直接调用。
/// 当前为【真实接口模式】：所有方法直接调用后端 HTTP 接口。
class AuthService {
  // ============ 单例 ============
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  // ============ 本地存储 ============
  SharedPreferences? _prefs;

  // ============ HTTP 客户端（可注入，便于本地测试） ============
  // 生产运行时保持 null，走 package:http 默认客户端。
  http.Client? _httpClient;

  /// 仅用于测试注入假 HTTP 客户端；不要在生产代码中调用。
  void setHttpClientForTest(http.Client client) {
    _httpClient = client;
  }

  http.Client get _client => _httpClient ?? http.Client();

  /// 初始化（在 main.dart 中调用一次）
  static Future<AuthService> init() async {
    final prefs = await SharedPreferences.getInstance();
    _instance._prefs = prefs;
    return _instance;
  }

  // ============ Getter ============
  String? get token => _prefs?.getString(AppConstants.tokenKey);

  // ============ 私有方法 ============
  Future<void> _saveToken(String token) async {
    await _prefs?.setString(AppConstants.tokenKey, token);
  }

  Future<void> _saveUser(User user) async {
    await _prefs?.setString(AppConstants.userKey, jsonEncode(user.toJson()));
  }

  /// 获取请求头（含Token）
  Map<String, String> _getHeaders({bool needAuth = true}) {
    final headers = {'Content-Type': 'application/json'};
    if (needAuth && token != null) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// 统一请求方法
  Future<ApiResponse<T>> _request<T>(
    String method,
    String endpoint, {
    Map<String, dynamic>? body,
    required T Function(dynamic) fromJsonT,
    bool needAuth = true,
  }) async {
    try {
      final url = Uri.parse('${AppConstants.baseUrl}$endpoint');
      final headers = _getHeaders(needAuth: needAuth);

      http.Response response;
      if (method == 'GET') {
        response = await _client.get(url, headers: headers);
      } else {
        response = await _client.post(
          url,
          headers: headers,
          body: jsonEncode(body),
        );
      }

      // 处理HTTP 401
      if (response.statusCode == 401) {
        await logout();
        throw Exception('登录已过期，请重新登录');
      }

      // 处理HTTP 500等
      if (response.statusCode >= 500) {
        throw Exception('服务器开小差了，请稍后再试');
      }

      final jsonData = jsonDecode(response.body);
      print('【请求$endpoint原始返回】$jsonData');
      return ApiResponse<T>.fromJson(jsonData, fromJsonT);
    } catch (e) {
      print('【网络请求失败】$endpoint: $e');
      rethrow;
    }
  }

  // ============================================================
  // ============ 以下是8个对外公开的方法 ============
  // ============================================================

  // ---------- 4.1 发送验证码 ----------
  /// 用途：李卓在登录页点击"获取验证码"时调用
  /// 接口：POST /api/v1/auth/code
  Future<void> sendCode(String phone) async {
    final response = await _request<dynamic>(
      'POST',
      AppConstants.sendCodeEndpoint,
      body: {'phone': phone},
      fromJsonT: (data) => data,
      needAuth: false,
    );
    if (!response.isSuccess) {
      throw Exception(_getErrorMessage(response.code, response.message));
    }
  }

  // ---------- 4.2 登录 ----------
  /// 用途：李卓点击"登录"按钮时调用
  /// 接口：POST /api/v1/auth/login
  /// 返回：User对象（登录成功后自动保存Token和User）
  Future<User> login(String phone, String code) async {
    final response = await _request<Map<String, dynamic>>(
      'POST',
      AppConstants.loginEndpoint,
      body: {'phone': phone, 'code': code},
      fromJsonT: (data) => data as Map<String, dynamic>,
      needAuth: false,
    );
    if (!response.isSuccess) {
      throw Exception(_getErrorMessage(response.code, response.message));
    }
    final data = response.data!;
    print('【登录响应】完整数据: $data');
    await _saveToken(data['token'] as String);
    final user = User(
      userId: data['userId'] ?? '',
      phone: data['phone'] ?? '',
      nickname: data['nickname'] ?? '用户',
      isBound: data['isBound'] ?? false,
      partnerId: data['partnerId'],
      partnerNickname: data['partnerNickname'],
      bindTime: data['bindTime'],
    );
    await _saveUser(user);
    return user;
  }

  // ---------- 4.3 获取用户信息 ----------
  /// 用途：组长进入首页、下拉刷新时调用
  /// 接口：GET /api/v1/user/me
  Future<User> getUserInfo() async {
    final response = await _request<Map<String, dynamic>>(
      'GET',
      AppConstants.userInfoEndpoint,
      fromJsonT: (data) => data as Map<String, dynamic>,
      needAuth: true,
    );
    if (!response.isSuccess) {
      throw Exception(_getErrorMessage(response.code, response.message));
    }
    final data = response.data!;
    final user = User(
      userId: data['userId'] ?? '',
      phone: data['phone'] ?? '',
      nickname: data['nickname'] ?? '用户',
      isBound: data['isBound'] ?? false,
      partnerId: data['partnerId'],
      partnerNickname: data['partnerNickname'],
      bindTime: data['bindTime'],
    );
    await _saveUser(user);
    return user;
  }

  // ---------- 4.4 生成绑定码 ----------
  /// 用途：组长进入绑定页时调用
  /// 接口：POST /api/v1/bind/generate
  /// 返回：绑定码
  Future<String> generateBindCode() async {
    final url = Uri.parse(
      '${AppConstants.baseUrl}${AppConstants.generateBindCodeEndpoint}',
    );
    final headers = _getHeaders(needAuth: true);

    try {
      final response = await _client.post(url, headers: headers);

      if (response.statusCode == 401) {
        await logout();
        throw Exception('登录已过期，请重新登录');
      }

      if (response.statusCode >= 500) {
        throw Exception('服务器开小差了，请稍后再试');
      }

      final jsonData = jsonDecode(response.body);
      print('generateBindCode 原始响应: $jsonData');

      final data = jsonData['data'] as Map<String, dynamic>;
      final bindCode = data['bindCode'].toString();
      return bindCode;
    } catch (e) {
      print('生成绑定码失败: $e');
      rethrow;
    }
  }

  // ---------- 4.5 使用绑定码 ----------
  /// 用途：组长点击"确认绑定"时调用
  /// 接口：POST /api/v1/bind/use
  /// 返回：伴侣信息（partnerId, partnerNickname），同时自动刷新本地用户信息
  Future<Map<String, String>> useBindCode(String code) async {
    final url = Uri.parse(
      '${AppConstants.baseUrl}${AppConstants.useBindCodeEndpoint}',
    );
    final headers = _getHeaders(needAuth: true);
    final body = jsonEncode({'bindCode': code});

    try {
      final response = await _client.post(url, headers: headers, body: body);

      if (response.statusCode == 401) {
        await logout();
        throw Exception('登录已过期，请重新登录');
      }

      if (response.statusCode >= 500) {
        throw Exception('服务器开小差了，请稍后再试');
      }

      final jsonData = jsonDecode(response.body);
      print('useBindCode 原始响应: $jsonData');
      // ========== 修复点：安全解析code，兼容string/int ==========
      final rawCode = jsonData['code'];
      final int codeResult =
          rawCode is int ? rawCode : int.parse(rawCode.toString());

      if (codeResult != 0) {
        throw Exception(
          _getErrorMessage(codeResult, jsonData['message'] ?? ''),
        );
      }

      final data = jsonData['data'] as Map<String, dynamic>;
      await getUserInfo();
      return {
        'partnerId': data['partnerId'].toString(),
        'partnerNickname': data['partnerNickname'].toString(),
      };
    } catch (e) {
      print('使用绑定码失败: $e');
      rethrow;
    }
  }

  // ---------- 4.6 解除绑定 ----------
  /// 用途：组长点击"解除绑定"时调用
  /// 接口：POST /api/v1/bind/unbind
  Future<void> unbind() async {
    final response = await _request<dynamic>(
      'POST',
      AppConstants.unbindEndpoint,
      fromJsonT: (data) => data,
      needAuth: true,
    );
    if (!response.isSuccess) {
      throw Exception(_getErrorMessage(response.code, response.message));
    }
    // 解绑成功，调用getUserInfo，拉取最新用户信息，更新本地存储
    await getUserInfo();
  }

  // ---------- 4.7 退出登录 ----------
  /// 用途：李卓或组长点击退出登录时调用
  Future<void> logout() async {
    await _prefs?.remove(AppConstants.tokenKey);
    await _prefs?.remove(AppConstants.userKey);
    print('【操作】已退出登录');
  }

  // ---------- 4.8 检查登录状态 ----------
  /// 用途：App启动时、路由守卫中判断是否登录
  bool isLoggedIn() {
    final token = _prefs?.getString(AppConstants.tokenKey);
    return token != null && token.isNotEmpty;
  }

  // ---------- 辅助方法 ----------
  /// 获取当前保存的用户信息（从本地读取）
  Future<User?> getCurrentUser() async {
    final userJson = _prefs?.getString(AppConstants.userKey);
    if (userJson == null) return null;
    try {
      return User.fromJson(jsonDecode(userJson));
    } catch (e) {
      return null;
    }
  }

  /// 错误码翻译（任务三：错误码映射表）
  String _getErrorMessage(int code, String defaultMessage) {
    switch (code) {
      // 100x: 验证码相关
      case 1001:
        return '请输入正确的手机号';
      case 1002:
        return '验证码发送太频繁，请稍后再试';
      case 1003:
        return '验证码发送失败，请重试';
      // 200x: 验证码验证
      case 2001:
        return '验证码错误，请重新输入';
      case 2002:
        return '验证码已过期，请重新获取';
      // 400x: Token相关
      case 4001:
        return '登录已过期，请重新登录';
      // 500x: 绑定码（生成与使用共用 5001，服务端文案不同，优先用服务端返回的）
      case 5001:
        return defaultMessage.isNotEmpty ? defaultMessage : '您已绑定伴侣';
      // 600x: 绑定码使用（6001 同时用于"未提供绑定码"和"绑定码不存在"）
      case 6001:
        return defaultMessage.isNotEmpty ? defaultMessage : '绑定码不存在，请检查是否输入正确';
      case 6002:
        return '绑定码已过期，请让对方重新生成';
      case 6003:
        return '不能绑定自己哦';
      case 6004:
        return '对方已绑定他人';
      // 700x: 解绑
      case 7001:
        return '您尚未绑定伴侣';
      // 通用 HTTP / 网络
      case 401:
        return '登录已过期，请重新登录';
      case 404:
        return '接口不存在，请联系客服';
      case 500:
        return '服务器开小差了，请稍后再试';
      case -1:
        return '网络异常，请检查网络连接';
      default:
        return defaultMessage.isNotEmpty ? defaultMessage : '操作失败，请稍后重试';
    }
  }
}
