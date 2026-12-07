import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lome/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lome/utils/app_constants.dart';

/// 本地假后端：把认证接口的响应固化在测试里，
/// 让 CI 无需连接线上 CloudBase 环境就能验证登录/绑定/解绑全流程。
MockClient _buildFakeBackend() {
  var bound = false;

  Map<String, dynamic> user() => {
    'userId': 'user-1',
    'phone': '13800138000',
    'nickname': '测试用户',
    'isBound': bound,
    'partnerId': bound ? 'partner-1' : null,
    'partnerNickname': bound ? '发送方' : null,
  };

  return MockClient((request) async {
    final path = request.url.path;
    final Map<String, dynamic> json;

    if (path == AppConstants.loginEndpoint) {
      json = {
        'code': 0,
        'message': 'ok',
        'data': {...user(), 'token': 'fake-token'},
      };
    } else if (path == AppConstants.userInfoEndpoint) {
      json = {'code': 0, 'message': 'ok', 'data': user()};
    } else if (path == AppConstants.generateBindCodeEndpoint) {
      json = {
        'code': 0,
        'message': 'ok',
        'data': {'bindCode': 'LOVE-ABCD-1234'},
      };
    } else if (path == AppConstants.useBindCodeEndpoint) {
      bound = true;
      json = {
        'code': 0,
        'message': 'ok',
        'data': {'partnerId': 'partner-1', 'partnerNickname': '发送方'},
      };
    } else if (path == AppConstants.unbindEndpoint) {
      bound = false;
      json = {'code': 0, 'message': 'ok', 'data': {}};
    } else {
      return http.Response(
        jsonEncode({'code': 404, 'message': '未 mock 的接口: $path', 'data': null}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }

    return http.Response(
      jsonEncode(json),
      200,
      headers: {'content-type': 'application/json'},
    );
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    // 每个用例前清空本地存储并注入本地假后端，保证单例状态隔离。
    SharedPreferences.setMockInitialValues({});
    AuthService().setHttpClientForTest(_buildFakeBackend());
    await AuthService.init();
  });

  group('AuthService 认证流程（本地假后端）', () {
    test('初始未登录：isLoggedIn() == false', () {
      expect(AuthService().isLoggedIn(), false);
    });

    test('login() 返回 User 并保存 Token', () async {
      final user = await AuthService().login('13800138000', '1234');

      expect(user.phone, '13800138000');
      expect(user.userId, isNotEmpty);
      expect(user.isBound, false);
      expect(AuthService().isLoggedIn(), true);
      expect(AuthService().token, isNotNull);
    });

    test('getCurrentUser() 能读回刚登录的用户', () async {
      await AuthService().login('13800138000', '1234');
      final current = await AuthService().getCurrentUser();

      expect(current, isNotNull);
      expect(current!.phone, '13800138000');
    });

    test('generateBindCode() 返回非空绑定码', () async {
      final code = await AuthService().generateBindCode();
      expect(code, isNotEmpty);
    });

    test('useBindCode() 返回伴侣信息且本地用户变为已绑定', () async {
      await AuthService().login('13800138000', '1234');
      final partner = await AuthService().useBindCode('LOVE-ABCD-1234');

      expect(partner['partnerId'], isNotEmpty);
      expect(partner['partnerNickname'], isNotEmpty);

      final current = await AuthService().getCurrentUser();
      expect(current!.isBound, true);
      expect(current.partnerId, isNotNull);
    });

    test('unbind() 后本地用户变回未绑定', () async {
      await AuthService().login('13800138000', '1234');
      await AuthService().useBindCode('LOVE-ABCD-1234');
      await AuthService().unbind();

      final current = await AuthService().getCurrentUser();
      expect(current!.isBound, false);
      expect(current.partnerId, isNull);
    });

    test('logout() 清除登录状态', () async {
      await AuthService().login('13800138000', '1234');
      expect(AuthService().isLoggedIn(), true);

      await AuthService().logout();
      expect(AuthService().isLoggedIn(), false);
      expect(await AuthService().getCurrentUser(), isNull);
    });
  });
}
