import 'package:lome/services/api_service.dart';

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
  static const String _basePath = '/api/v1/chat';

  /// 发送文本消息，返回新消息对象
  static Future<ChatMessage> send(String content) async {
    final response = await ApiService.post(
      '$_basePath/send',
      body: {'content': content},
    );
    if (response['code'] != 0) {
      throw Exception(response['message'] ?? '发送失败');
    }
    final data = response['data'] as Map<String, dynamic>? ?? {};
    // 发送接口只回传 content/createTime，本地补齐其余字段
    return ChatMessage(
      id: (data['id'] ?? '') as String,
      authorId: '',
      content: (data['content'] ?? '') as String,
      isMine: true,
      isRead: false,
      createTime: (data['createTime'] ?? 0) as int,
    );
  }

  /// 拉取聊天记录（倒序、游标分页），同时把对方消息标记为已读
  static Future<Map<String, dynamic>> fetchList({
    int pageSize = 20,
    int? cursor,
  }) async {
    final query = {'pageSize': pageSize.toString()};
    if (cursor != null && cursor > 0) {
      query['cursor'] = cursor.toString();
    }
    final response = await ApiService.get('$_basePath/list', query: query);
    if (response['code'] != 0) {
      throw Exception(response['message'] ?? '获取聊天记录失败');
    }
    final data = response['data'] as Map<String, dynamic>? ?? {};
    final list = (data['list'] as List?)?.map((e) => ChatMessage.fromJson(e)).toList() ?? [];
    return {
      'list': list,
      'hasMore': data['hasMore'] ?? false,
      'nextCursor': data['nextCursor'],
    };
  }
}
