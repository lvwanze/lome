import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:lome/services/auth_service.dart';
import 'package:lome/utils/app_constants.dart';

import 'coread_book.dart';
import 'coread_service.dart';

/// 按当前登录和绑定关系创建实例。颜色按两端相同的用户 ID 顺序确定。
class CoreadApi implements CoreadService {
  CoreadApi._(this.viewerId, this._partnerId, this._token, this._client);

  static Future<CoreadApi> current({http.Client? client}) async {
    final auth = await AuthService.init();
    final user = await auth.getCurrentUser();
    final token = auth.token;
    if (token == null || token.isEmpty || user == null || user.userId.isEmpty) {
      throw const CoreadException(4001, '请先登录');
    }
    final partner = user.partnerId;
    if (!user.isBound ||
        partner == null ||
        partner.isEmpty ||
        partner == user.userId) {
      throw const CoreadException(13003, '绑定后才能共读');
    }
    return CoreadApi._(user.userId, partner, token, client);
  }

  @override
  final String viewerId;
  final String _partnerId;
  final String _token;
  final http.Client? _client;
  final _positions = <String, String>{};

  @override
  String get firstAuthorId =>
      viewerId.compareTo(_partnerId) < 0 ? viewerId : _partnerId;

  Future<void> _checkSession() async {
    final auth = AuthService();
    final user = await auth.getCurrentUser();
    if (auth.token != _token || user?.userId != viewerId) {
      throw const CoreadException(4001, '登录已变化，请重新进入书架');
    }
    if (user?.isBound != true || user?.partnerId != _partnerId) {
      throw const CoreadException(13003, '绑定关系已变化，请重新进入书架');
    }
  }

  Future<Map<String, dynamic>> _request(
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    await _checkSession();
    final uri = Uri.parse(
      '${AppConstants.baseUrl}/api/v1/${path == 'agent/invoke' ? path : 'coread/$path'}',
    ).replace(queryParameters: query);
    final headers = {
      'Authorization': 'Bearer $_token',
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json; charset=utf-8',
    };
    final client = _client ?? http.Client();
    try {
      final response = await (body == null
              ? client.get(uri, headers: headers)
              : client.post(uri, headers: headers, body: jsonEncode(body)))
          .timeout(const Duration(seconds: 10));
      await _checkSession();
      if (response.statusCode == 401) {
        throw const CoreadException(4001, '请重新登录');
      }
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is! Map<String, dynamic> || json['code'] is! int) {
        throw const CoreadException(-1, '共读响应格式错误');
      }
      final code = json['code'] as int;
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          code != 0) {
        throw CoreadException(
          code == 0 ? response.statusCode : code,
          json['message']?.toString() ?? '共读请求失败',
        );
      }
      final data = json['data'];
      if (data is! Map<String, dynamic>) {
        throw const CoreadException(-1, '缺少共读数据');
      }
      return data;
    } on FormatException {
      throw const CoreadException(-1, '无法解析共读响应');
    } finally {
      if (_client == null) client.close();
    }
  }

  @override
  Future<List<ReadingBook>> books() async {
    final data = await _request('books');
    final result = <ReadingBook>[];
    for (final row in data['books'] as List) {
      final book = ReadingBook(
        row['bookId'],
        row['title'],
        row['author'],
        [
          for (final c in row['chapters'] as List)
            ReadingChapter(c['title'], List<String>.from(c['paragraphs'])),
        ],
        status: BookStatus.values.byName(row['status']),
        cover: row['cover'],
        myFinished: row['myFinished'] == true,
        source: row['source'],
      );
      final anchor = row['lastAnchor'] as String?;
      if (anchor != null && book.locate(anchor) != null) {
        _positions.putIfAbsent(book.id, () => anchor);
      }
      result.add(book);
    }
    return List.unmodifiable(result);
  }

  @override
  String? lastAnchor(String bookId) => _positions[bookId];

  @override
  Future<String> create(
    String title,
    String author,
    List<ReadingChapter> chapters, {
    required bool fromTxt,
    required String requestId,
    String? cover,
  }) async {
    final data = await _request(
      'book/create',
      body: {
        'title': title,
        'author': author,
        if (cover != null) 'cover': cover,
        'source': fromTxt ? 'txt' : 'manual',
        'chapters': [
          for (final c in chapters)
            {'title': c.title, 'paragraphs': c.paragraphs},
        ],
        'clientRequestId': requestId,
      },
    );
    return data['bookId'] as String;
  }

  @override
  Future<String> write(
    String bookId,
    String anchor,
    EntryKind kind,
    String text,
    String requestId,
  ) {
    if (kind == EntryKind.question) {
      throw ArgumentError('问答由 agent/invoke 生成，不能作为普通批注写入');
    }
    if (kind == EntryKind.note) {
      return createNote(bookId, text, requestId, anchor: anchor);
    }
    return _comment(bookId, anchor, text, requestId);
  }

  Future<String> _comment(
    String bookId,
    String anchor,
    String text,
    String requestId,
  ) async {
    final data = await _request(
      'annotation/create',
      body: {
        'bookId': bookId,
        'anchorId': anchor,
        'content': text,
        'clientRequestId': requestId,
      },
    );
    return data['annotationId'] as String;
  }

  Future<String> createNote(
    String bookId,
    String text,
    String requestId, {
    String? anchor,
    List<String> tags = const [],
  }) async {
    final data = await _request(
      'note/create',
      body: {
        'bookId': bookId,
        if (anchor != null) 'anchorId': anchor,
        'content': text,
        'tags': tags,
        'clientRequestId': requestId,
      },
    );
    return data['noteId'] as String;
  }

  @override
  Future<ReadingDelta> sync(String bookId, String? since, String anchor) async {
    // 当前段落仅用于本人续读，GET 只传书目与不透明游标。
    _positions[bookId] = anchor;
    final data = await _request(
      'sync',
      query: {'bookId': bookId, if (since != null) 'since': since},
    );
    final items = <ReadingEntry>[];
    for (final row in data['items'] as List) {
      if (row['bookId'] != bookId ||
          (row['authorId'] != viewerId && row['authorId'] != _partnerId)) {
        throw const FormatException('批注不属于本书或当前关系');
      }
      items.add(ReadingEntry.fromShared(row));
    }
    final notes = <ReadingEntry>[];
    if (since == null) {
      for (final note in data['myNotes'] as List? ?? const []) {
        if ((note['ownerId'] != null && note['ownerId'] != viewerId) ||
            (note['bookId'] != null && note['bookId'] != bookId)) {
          continue;
        }
        notes.add(
          ReadingEntry(
            note['noteId'],
            note['anchorId'] ?? '',
            viewerId,
            '自己',
            EntryKind.note,
            note['content'],
            createdAt: DateTime.parse(note['createdAt']),
            tags: List<String>.unmodifiable(note['tags']),
          ),
        );
      }
    }
    return (
      items: items,
      myNotes: notes,
      nextCursor: data['nextCursor'] as String,
      hasMore: data['hasMore'] as bool,
      partnerLastAnchor: data['partnerLastAnchor'] as String?,
    );
  }

  @override
  Future<ReadingFinish> finish(String bookId) async {
    final data = await _request('finish', body: {'bookId': bookId});
    final state = _finishState(data);
    if (!state.myFinished) throw const FormatException('未确认读完');
    return state;
  }

  ReadingFinish _finishState(Map<String, dynamic> data) {
    if (data case {
      'myFinished': bool mine,
      'bothFinished': bool both,
    } when mine || !both) {
      return (myFinished: mine, bothFinished: both);
    }
    throw const FormatException('读完状态无效');
  }

  @override
  Future<SummonResult> ask(
    String bookId,
    String anchor,
    String passage,
    String text,
    String requestId, {
    String? summonId,
  }) async {
    final data = await _request(
      'agent/invoke',
      body: {
        'mode': 'coread',
        'bookId': bookId,
        'anchorId': anchor,
        'passage': passage,
        'question': text,
        'trigger': 'inline',
        'clientRequestId': requestId,
        if (summonId != null) 'summonId': summonId,
      },
    );
    final id = data['summonId'] as String;
    if (id.isEmpty || (summonId != null && summonId != id)) {
      throw const FormatException('召唤编号不匹配');
    }
    return (
      summonId: id,
      turns: parseTurns(data['turns']),
      fallback: data['fallback'] as bool,
    );
  }

  @override
  Future<String> sendCircle(
    String bookId,
    String text,
    String requestId, {
    required String date,
  }) async {
    final data = await _request(
      'circle/message',
      body: {
        'bookId': bookId,
        'date': date,
        'content': text,
        'clientRequestId': requestId,
      },
    );
    return data['messageId'] as String;
  }

  @override
  Future<CircleDelta> circleSync(
    String bookId,
    String? since, {
    String? date,
  }) async {
    final data = await _request(
      'circle/sync',
      query: {
        'bookId': bookId,
        if (date != null) 'date': date,
        if (since != null) 'since': since,
      },
    );
    final finish = _finishState(data);
    final day = data['date'] as String?;
    final cursor = data['nextCursor'] as String?;
    final more = data['hasMore'] as bool;
    final rows = data['items'] as List;
    if (!finish.bothFinished) {
      if (day != null ||
          date != null ||
          rows.isNotEmpty ||
          more ||
          cursor != null) {
        throw const FormatException('未读齐时不能返回读书会数据');
      }
    } else if (day == null ||
        day.length != 10 ||
        DateTime.tryParse(day)?.toIso8601String().split('T').first != day ||
        (date != null && date != day) ||
        cursor == null ||
        cursor.isEmpty) {
      throw const FormatException('读书会节点或游标不匹配');
    }
    final items = <CircleMessage>[];
    for (final row in rows) {
      final opening = since == null && items.isEmpty;
      final agent = row['role'] == 'agent';
      if ((row['bookId'] != null && row['bookId'] != bookId) ||
          (row['date'] != null && row['date'] != day) ||
          (opening && !agent) ||
          (agent
              ? (opening ? row['replyTo'] != null : row['replyTo'] is! String)
              : row['role'] != 'user' ||
                  ![viewerId, _partnerId].contains(row['authorId']) ||
                  row['replyTo'] != null)) {
        throw const FormatException('读书会消息无效');
      }
      items.add((
        agent: agent,
        fallback: row['fallback'] == true,
        id: row['messageId'] as String,
        author: row['authorName'] as String,
        text: row['content'] as String,
        time: DateTime.parse(row['createdAt']),
        replyTo: row['replyTo'] as String?,
      ));
    }
    return (
      finish: finish,
      date: day,
      items: items,
      nextCursor: cursor,
      hasMore: more,
    );
  }
}
