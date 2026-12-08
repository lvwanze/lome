import 'dart:convert';
import 'package:http/http.dart' as http;

/// 聊天消息（纯文本）
class ChatMessage {
  final String id;
  final String authorId;
  final String content;
  final bool isMine;
  final bool isRead;
  final int createTime;

  ChatMessage({
    required this.id,
    required this.authorId,
    required this.content,
    required this.isMine,
    required this.isRead,
    required this.createTime,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] ?? '',
      authorId: json['authorId'] ?? '',
      content: json['content'] ?? '',
      isMine: json['isMine'] ?? false,
      isRead: json['isRead'] ?? false,
      createTime: json['createTime'] ?? 0,
    );
  }
}

class ChatService {
  /// 聊天独立后端（civil-fox 环境），与主后端 love-app1 互不影响。
  /// 鉴权为联调版：客户端自报 userId/partnerId；迁移主后端后恢复 JWT。
  static const String chatBaseUrl =
      'https://civil-fox-d2gd8r6jfa7145224-1454600551.ap-shanghai.app.tcloudbase.com';

  final String userId;
  final String partnerId;

  ChatService({required this.userId, required this.partnerId});

  // ============ 独立后端请求（无需 Authorization） ============
  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> data,
  ) async {
    final uri = Uri.parse('$chatBaseUrl$path');
    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 15));
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// 发送文本消息，返回新消息对象
  Future<ChatMessage> send(String content) async {
    final response = await _post('/api/v1/chat/send', {
      'userId': userId,
      'partnerId': partnerId,
      'content': content,
    });
    if (response['code'] != 0) {
      throw Exception(response['message'] ?? '发送失败');
    }
    final data = response['data'] as Map<String, dynamic>? ?? {};
    // 发送接口只回传 content/createTime，本地补齐其余字段
    return ChatMessage(
      id: (data['id'] ?? '') as String,
      authorId: userId,
      content: (data['content'] ?? '') as String,
      isMine: true,
      isRead: false,
      createTime: (data['createTime'] ?? 0) as int,
    );
  }

  /// 拉取聊天记录（倒序、游标分页），同时把对方消息标记为已读
  /// 注：新版 HTTP 网关下 GET query 传参不可靠，统一用 POST body 传参
  Future<Map<String, dynamic>> fetchList({
    int pageSize = 20,
    int? cursor,
  }) async {
    final body = <String, dynamic>{
      'userId': userId,
      'partnerId': partnerId,
      'pageSize': pageSize,
    };
    if (cursor != null && cursor > 0) {
      body['cursor'] = cursor;
    }
    final response = await _post('/api/v1/chat/list', body);
    if (response['code'] != 0) {
      throw Exception(response['message'] ?? '获取聊天记录失败');
    }
    final data = response['data'] as Map<String, dynamic>? ?? {};
    final list =
        (data['list'] as List?)?.map((e) => ChatMessage.fromJson(e)).toList() ??
        [];
    return {
      'list': list,
      'hasMore': data['hasMore'] ?? false,
      'nextCursor': data['nextCursor'],
    };
  }
}
