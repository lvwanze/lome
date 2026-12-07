import 'dart:convert';

import 'package:lome/models/message_model.dart';
import 'package:lome/services/api_service.dart';
import 'package:lome/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MessageService {
  static const String _basePath = '/api/v1/messages';
  static const _readTimeout = Duration(seconds: 10);

  /// 获取留言列表
  static Future<Map<String, dynamic>> getList({
    required String type,
    int pageSize = 20,
    int? cursor,
  }) async {
    final query = {'type': type, 'pageSize': pageSize.toString()};
    if (cursor != null) {
      query['cursor'] = cursor.toString();
    }
    return ApiService.get(
      '$_basePath/list',
      query: query,
    ).timeout(_readTimeout);
  }

  /// 获取留言详情
  static Future<Map<String, dynamic>> getDetail(String messageId) async {
    return ApiService.get(
      '$_basePath/detail',
      query: {'messageId': messageId},
    ).timeout(_readTimeout);
  }

  static bool hasReadReceipt(Map<String, dynamic> data) {
    if (data['isRead'] is bool) return data['isRead'] == true;
    final read = data['readTime'];
    final edited = data['updateTime'];
    return read is num &&
        read > 0 &&
        (edited == null || (edited is num && read >= edited));
  }

  /// 详情可能返回写入前的快照；只认可同一封、同一版正文的回执。
  static Future<bool> confirmRead(
    Message message, {
    required bool isMine,
    int? version,
    Map<String, dynamic>? detailResponse,
  }) async {
    bool matches(Map<String, dynamic> data, {bool receiptOnly = false}) {
      final id = data['id'] ?? data['_id'] ?? data['messageId'];
      if (id != message.id &&
          !(receiptOnly && id == null && !data.containsKey('content'))) {
        return false;
      }
      if (!hasReadReceipt(data)) return false;
      final updated = OpenedMessageHistory.updateTimeOf(data);
      if (version != null && updated != null) return version == updated;
      final current = Message.fromJson({
        ...message.toJson(),
        ...data,
        'isRead': true,
      });
      return OpenedMessageHistory._fingerprint(current) ==
          OpenedMessageHistory._fingerprint(message);
    }

    try {
      final detail = detailResponse ?? await getDetail(message.id);
      final data = detail['data'];
      if (detail['code'] == 0 &&
          data is Map<String, dynamic> &&
          matches(data, receiptOnly: true)) {
        return true;
      }
      if (detail['code'] == 4005 || detail['code'] == 4006) return false;
    } catch (_) {
      // 请求中断时，服务器可能已经写入，继续用列表核对。
    }
    try {
      final result = await getList(
        type: isMine ? 'mine' : 'partner',
        cursor: message.createTime + 1,
      );
      final rows = result['data']?['list'];
      return result['code'] == 0 &&
          rows is List &&
          rows.whereType<Map<String, dynamic>>().any((row) => matches(row));
    } catch (_) {
      return false;
    }
  }

  /// 批量已读（谨慎使用：会把对方全部未读留言标已读，不要在进入列表/详情时调用）
  static Future<Map<String, dynamic>> markAllRead() async {
    return await ApiService.put('$_basePath/read');
  }

  /// 标记单条已读：复用 messageDetail 的「查看详情即已读」兜底逻辑，
  /// 避免调用会影响全部留言的批量已读接口
  static Future<Map<String, dynamic>> markOneReadByViewing(
    String messageId,
  ) async {
    return await getDetail(messageId);
  }

  /// 删除留言
  static Future<Map<String, dynamic>> delete(String messageId) async {
    return await ApiService.post(
      '$_basePath/delete',
      body: {'messageId': messageId},
    );
  }

  /// 回应留言
  static Future<Map<String, dynamic>> reply({
    required String messageId,
    required String content,
  }) async {
    return await ApiService.post(
      '$_basePath/reply',
      body: {'messageId': messageId, 'content': content},
    );
  }

  /// 发布留言
  static Future<Map<String, dynamic>> create({
    required String content,
    List<String>? images,
    String? emotionTag,
  }) async {
    return await ApiService.post(
      '$_basePath/create',
      body: {
        'content': content,
        'images': images ?? [],
        'emotionTag': emotionTag,
      },
    );
  }

  /// 编辑留言  ← 新增
  static Future<Map<String, dynamic>> update({
    required String messageId,
    required String content,
    List<String>? images,
    String? emotionTag,
  }) async {
    return await ApiService.post(
      '$_basePath/update',
      body: {
        'messageId': messageId,
        'content': content,
        'images': images ?? [],
        'emotionTag': emotionTag,
      },
    );
  }
}

/// 接收方在本机实际查看过的版本。发送方的已读回执仍由接口提供。
class OpenedMessageHistory {
  OpenedMessageHistory._(this._prefs, this._readerId);

  final SharedPreferences _prefs;
  final String? _readerId;
  final Map<String, String> _session = {};

  static Future<OpenedMessageHistory> load() async {
    final auth = await AuthService.init();
    final user = await auth.getCurrentUser();
    return OpenedMessageHistory._(
      await SharedPreferences.getInstance(),
      user?.userId,
    );
  }

  String _key(Message message) =>
      'lome.openedMessage.${jsonEncode([_readerId, message.authorId, message.id])}';

  bool get _hasReader => _readerId != null && _readerId.isNotEmpty;

  String? _saved(String key) =>
      _session[key] ?? (_hasReader ? _prefs.getString(key) : null);

  static int? updateTimeOf(Map<String, dynamic> data) =>
      int.tryParse(data['updateTime']?.toString() ?? '');

  bool contains(Message message, int? updateTime) {
    final key = _key(message);
    final saved = _saved(key);
    if (saved == null) return false;
    final parts = saved.split(':');
    if (parts.length != 2) return false;
    final savedTime = int.tryParse(parts.first);
    if (savedTime != null && updateTime != null && savedTime != updateTime) {
      return false;
    }
    return parts.last == _fingerprint(message);
  }

  Future<void> remember(Message message, int? updateTime) async {
    final key = _key(message);
    final digest = _fingerprint(message);
    final version = '${updateTime ?? ''}:$digest';
    final saved = _saved(key);
    if (saved == version ||
        (updateTime == null && saved?.endsWith(':$digest') == true)) {
      return;
    }
    _session[key] = version;
    if (_hasReader) {
      try {
        await _prefs.setString(key, version);
      } catch (_) {
        // 浏览器禁用存储时，本次会话仍可以记住拆封。
      }
    }
  }

  // 旧列表没有 updateTime。对可编辑字段计算稳定的 FNV-1a 摘要，
  // 图片使用资源路径，临时签名轮换不算编辑。本地只保存摘要。
  static String _fingerprint(Message message) {
    final content = jsonEncode([
      message.content,
      message.emotionTag ?? '',
      for (final image in message.images) _imageFile(image),
    ]);
    var hash = BigInt.parse('cbf29ce484222325', radix: 16);
    final prime = BigInt.from(1099511628211);
    for (final byte in utf8.encode(content)) {
      hash = ((hash ^ BigInt.from(byte)) * prime).toUnsigned(64);
    }
    return hash.toRadixString(16);
  }

  static String _imageFile(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return url;
    if (uri.scheme == 'cloud' || uri.host.endsWith('.tcb.qcloud.la')) {
      return uri.path;
    }
    final params =
        Map.of(uri.queryParametersAll)
          ..remove('sign')
          ..remove('signature');
    return uri.removeFragment().replace(queryParameters: params).toString();
  }
}
