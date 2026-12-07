/// 全局常量配置
/// 集中管理接口地址、接口路径、本地存储 Key
class AppConstants {
  AppConstants._();

  // ========== Base URL ==========
  // 默认指向演示环境；联调自有环境时用编译参数覆盖，不要改这里：
  // flutter run --dart-define=CLOUD_BASE_URL=https://<你的环境域名>
  static const String baseUrl = String.fromEnvironment(
    'CLOUD_BASE_URL',
    defaultValue:
        'https://love-app1-0g8yva6l11e713ef-1418513210.ap-shanghai.app.tcloudbase.com',
  );

  // ========== 接口路径 ==========
  static const String sendCodeEndpoint = '/api/v1/auth/code'; // 接口1 发送验证码
  static const String loginEndpoint = '/api/v1/auth/login'; // 接口2 登录
  static const String userInfoEndpoint = '/api/v1/user/me'; // 接口3 获取我的信息
  static const String generateBindCodeEndpoint =
      '/api/v1/bind/generate'; // 接口4 生成绑定码
  static const String useBindCodeEndpoint = '/api/v1/bind/use'; // 接口5 使用绑定码
  static const String unbindEndpoint = '/api/v1/bind/unbind'; // 接口6 解除绑定

  // ========== 本地存储 Key ==========
  static const String tokenKey = 'lome_token';
  static const String userKey = 'lome_user';
}
