import 'dart:convert';
import 'package:uuid/uuid.dart';
import 'coread_book.dart';

class CoreadException implements Exception {
  const CoreadException(this.code, this.message);
  final int code;
  final String message;
  @override
  String toString() => message;
}

typedef ReadingFinish =
    ({String anchor, String? question, String? answer, bool fallback});

enum EntryKind { comment, note, question }

class ReadingEntry {
  const ReadingEntry(
    this.id,
    this.anchor,
    this.authorId,
    this.authorName,
    this.kind,
    this.text, {
    this.answer,
    this.createdAt,
    this.tags = const [],
  });
  final String id;
  final String anchor;
  final String authorId;
  final String authorName;
  final EntryKind kind;
  final String text;
  final String? answer;
  final DateTime? createdAt;
  final List<String> tags;

  /// C6.3 共享区只接收普通批注与问答，私有笔记必须从本人通道读取。
  factory ReadingEntry.fromShared(Map<String, dynamic> item) {
    final kind = item['kind'];
    if (kind != 'comment' && kind != 'agent_question') {
      throw const FormatException('未知共享批注类型');
    }
    final content = item['content'] as String;
    final pair =
        kind == 'agent_question'
            ? jsonDecode(content) as Map<String, dynamic>
            : null;
    if (pair != null && (pair['q'] is! String || pair['a'] is! String)) {
      throw const FormatException('问答内容不完整');
    }
    return ReadingEntry(
      item['annotationId'] as String,
      item['anchorId'] as String,
      item['authorId'] as String,
      item['authorName'] as String,
      pair == null ? EntryKind.comment : EntryKind.question,
      pair == null ? content : pair['q'] as String,
      answer: pair?['a'] as String?,
      createdAt:
          item['createdAt'] == null ? null : DateTime.parse(item['createdAt']),
    );
  }
}

typedef ReadingDelta =
    ({
      List<ReadingEntry> items,
      List<ReadingEntry> myNotes,
      String nextCursor,
      bool hasMore,
      String? partnerLastAnchor,
    });

abstract interface class CoreadService {
  String get viewerId;
  String get firstAuthorId;
  Future<List<ReadingBook>> books();
  Future<String> create(
    String title,
    String author,
    List<ReadingChapter> chapters, {
    required bool fromTxt,
    required String requestId,
    String? cover,
  });
  String? lastAnchor(String bookId);
  Future<ReadingDelta> sync(String bookId, String? since, String anchor);
  Future<String> write(
    String bookId,
    String anchor,
    EntryKind kind,
    String text,
    String requestId,
  );
  Future<ReadingFinish> finish(String bookId);
}

/// 一次演示只用一个房间。两个客户端共享书与批注，私有区按身份分别保存。
class DemoReadingRoom {
  DemoReadingRoom({bool seed = true}) {
    if (!seed) return;
    final book = ReadingBook(
      'shore',
      '等潮水来',
      '林岚',
      splitReadingText(
        '第一章 末班车\n车窗外的盐田一格一格亮起来，像有人在海边摊开了一封信。\n\n'
        '我们在最后一站下车。站牌背面有一张手写的潮汐表，最早的一班船，要等到明天。\n\n'
        '“那就慢慢走吧。”她说。\n'
        '第二章 灯塔\n风把灯塔的影子折进水里，又把它展开。\n\n'
        '我们在石阶上坐到天黑，谁也没提起回程。',
      ),
    );
    _books.add(book);
    _shared[book.id] = [
      const ReadingEntry(
        'a1',
        'shore:0:0',
        'b',
        '小屿',
        EntryKind.comment,
        '想起我们坐过的那趟海边列车。',
      ),
      ReadingEntry.fromShared({
        'annotationId': 'a2',
        'anchorId': 'shore:1:0',
        'authorId': 'b',
        'authorName': '小屿',
        'kind': 'agent_question',
        'content': jsonEncode({
          'q': '等船的夜里，可以做什么？',
          'a': '不妨各自挑一盏远处的灯，讲讲它背后的故事。',
        }),
      }),
    ];

    _books.add(
      ReadingBook(
        'rain',
        '听雨手记',
        '徐青',
        splitReadingText('雨点落在铁皮屋檐上，像一把摊开的豆子。'),
        status: BookStatus.finished,
      ),
    );
    _books.add(
      ReadingBook(
        'island',
        '岛上的邮局',
        '南枝',
        splitReadingText('每逢星期三，船长会把信送到岛上。'),
        status: BookStatus.archived,
      ),
    );
  }

  final _books = <ReadingBook>[];
  final _shared = <String, List<ReadingEntry>>{};
  final _notes = <(String, String), List<ReadingEntry>>{};
  final _progress = <(String, String), String>{};
  final _finished = <String, ReadingFinish>{};
  final _requests = <String, Record>{};

  DemoCoreadService client({bool second = false}) =>
      DemoCoreadService._(this, second);
}

class DemoCoreadService implements CoreadService {
  DemoCoreadService._(this._room, this._second);
  final DemoReadingRoom _room;
  final bool _second;
  @override
  String get viewerId => _second ? 'b' : 'a';
  @override
  String get firstAuthorId => 'a';

  @override
  Future<List<ReadingBook>> books() async => List.unmodifiable(_room._books);

  bool _duplicate(String id, Record value) {
    final previous = _room._requests[id];
    final request = (viewerId, value);
    if (previous != null && previous != request) throw StateError('请求内容已变化');
    _room._requests[id] = request;
    return previous != null;
  }

  @override
  Future<String> create(
    String title,
    String author,
    List<ReadingChapter> chapters, {
    required bool fromTxt,
    required String requestId,
    String? cover,
  }) async {
    final book = ReadingBook(
      requestId,
      title,
      author,
      chapters,
      cover: cover,
      source: fromTxt ? 'txt' : 'manual',
    );
    if (title.trim().isEmpty) throw const FormatException('请填写书名');
    final body = chapters
        .map((c) => [c.title, ...c.paragraphs].join('\n'))
        .join('\n\n');
    if (!_duplicate(requestId, (title, author, body, fromTxt, cover))) {
      _room._books.insert(0, book);
    }
    return book.id;
  }

  @override
  String? lastAnchor(String bookId) => _room._progress[(viewerId, bookId)];

  void _check(String bookId, String anchor) {
    final book = _room._books.firstWhere((b) => b.id == bookId);
    if (book.locate(anchor) == null) throw const FormatException('无效段落');
  }

  @override
  Future<ReadingDelta> sync(String bookId, String? since, String anchor) async {
    _check(bookId, anchor);
    _room._progress[(viewerId, bookId)] = anchor;
    final all = _room._shared[bookId] ?? const <ReadingEntry>[];
    final start = since == null ? 0 : int.tryParse(since);
    if (start == null || start < 0 || start > all.length) {
      throw const CoreadException(13205, '同步游标失效');
    }
    final items = all.skip(start).take(10).toList();
    final end = start + items.length;
    return (
      items: items,
      myNotes: List<ReadingEntry>.unmodifiable(
        since == null ? _room._notes[(viewerId, bookId)] ?? const [] : const [],
      ),
      nextCursor: '$end',
      hasMore: end < all.length,
      partnerLastAnchor:
          all.reversed.where((e) => e.authorId != viewerId).firstOrNull?.anchor,
    );
  }

  @override
  Future<String> write(
    String bookId,
    String anchor,
    EntryKind kind,
    String text,
    String requestId,
  ) async {
    _check(bookId, anchor);
    if (text.trim().isEmpty) throw const FormatException('请先填写内容');
    if (_duplicate(requestId, (anchor, kind, text))) return requestId;
    final entries =
        kind == EntryKind.note
            ? (_room._notes[(viewerId, bookId)] ??= [])
            : (_room._shared[bookId] ??= []);
    entries.add(
      ReadingEntry(
        requestId,
        anchor,
        viewerId,
        _second ? '小屿' : '阿澄',
        kind,
        text,
        createdAt: DateTime.now(),
        answer:
            kind == EntryKind.question ? '读到这里，哪一个细节让你停了下来？也听听 TA 的答案吧。' : null,
      ),
    );
    return requestId;
  }

  @override
  Future<ReadingFinish> finish(String bookId) async {
    final previous = _room._finished[bookId];
    if (previous != null) return previous;
    final index = _room._books.indexWhere((b) => b.id == bookId);
    final book = _room._books[index];
    if (book.status != BookStatus.reading) throw StateError('这本书不在阅读中');
    _room._books[index] = ReadingBook(
      book.id,
      book.title,
      book.author,
      book.chapters,
      status: BookStatus.finished,
      source: book.source,
      cover: book.cover,
    );
    final anchor = lastAnchor(bookId) ?? book.anchor(0, 0);
    const question = '我们一起想想，最想读给彼此听的是哪一段？';
    const answer = '选一段最想分享的文字，给对方留一句批注吧。';
    _room._shared
        .putIfAbsent(bookId, () => [])
        .add(
          ReadingEntry(
            const Uuid().v4(),
            anchor,
            viewerId,
            _second ? '小屿' : '阿澄',
            EntryKind.question,
            question,
            answer: answer,
            createdAt: DateTime.now(),
          ),
        );
    return _room._finished[bookId] = (
      anchor: anchor,
      question: question,
      answer: answer,
      fallback: true,
    );
  }
}
