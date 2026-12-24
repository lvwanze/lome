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

typedef ReadingFinish = ({bool myFinished, bool bothFinished});
typedef ReadingTurn = ({String q, String a});
typedef SummonResult =
    ({String summonId, List<ReadingTurn> turns, bool fallback});

List<ReadingTurn> parseTurns(Object? data) {
  if (data is! List || data.isEmpty) throw const FormatException('缺少问答');
  return List.unmodifiable(
    data.map<ReadingTurn>((row) {
      if (row case {
        'q': String q,
        'a': String a,
      } when q.trim().isNotEmpty && a.trim().isNotEmpty) {
        return (q: q, a: a);
      }
      throw const FormatException('问答内容不完整');
    }),
  );
}

typedef CircleMessage =
    ({
      String id,
      String author,
      String text,
      DateTime time,
      String? replyTo,
      bool agent,
      bool fallback,
    });
typedef CircleDelta =
    ({
      ReadingFinish finish,
      String? date,
      List<CircleMessage> items,
      String? nextCursor,
      bool hasMore,
    });

enum EntryKind { comment, note, question }

class ReadingEntry {
  const ReadingEntry(
    this.id,
    this.anchor,
    this.authorId,
    this.authorName,
    this.kind,
    this.text, {
    this.turns = const [],
    this.summonId,
    this.createdAt,
    this.tags = const [],
  });
  final String id;
  final String anchor;
  final String authorId;
  final String authorName;
  final EntryKind kind;
  final String text;
  final List<ReadingTurn> turns;
  final String? summonId;
  final DateTime? createdAt;
  final List<String> tags;

  /// C6.3 共享区只接收普通批注与问答，私有笔记必须从本人通道读取。
  factory ReadingEntry.fromShared(Map<String, dynamic> item) {
    final kind = item['kind'];
    if (kind != 'comment' && kind != 'agent_question') {
      throw const FormatException('未知共享批注类型');
    }
    final content = item['content'] as String;
    final question = kind == 'agent_question';
    final summonId = question ? item['summonId'] : null;
    if (question && (summonId is! String || summonId.trim().isEmpty)) {
      throw const FormatException('缺少召唤编号');
    }
    final turns =
        question
            ? parseTurns(jsonDecode(content)['turns'])
            : const <ReadingTurn>[];
    return ReadingEntry(
      item['annotationId'] as String,
      item['anchorId'] as String,
      item['authorId'] as String,
      item['authorName'] as String,
      question ? EntryKind.question : EntryKind.comment,
      question ? turns.last.q : content,
      turns: turns,
      summonId: summonId,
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
  Future<SummonResult> ask(
    String bookId,
    String anchor,
    String passage,
    String text,
    String requestId, {
    String? summonId,
  });
  Future<String> sendCircle(
    String bookId,
    String text,
    String requestId, {
    required String date,
  });
  Future<CircleDelta> circleSync(String bookId, String? since, {String? date});
}

/// 一次演示只用一个房间。两个客户端共享书与批注，私有区按身份分别保存。
class DemoReadingRoom {
  DemoReadingRoom({bool seed = true, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    if (!seed) return;
    _finished['rain'] = {'a', 'b'};
    _openCircle('rain');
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
        'summonId': 's1',
        'content': jsonEncode({
          'turns': [
            {'q': '等船的夜里，可以做什么？', 'a': '不妨各自挑一盏远处的灯，讲讲它背后的故事。'},
            {'q': '从哪盏灯开始？', 'a': '就从水面上那盏忽明忽暗的灯开始吧。'},
          ],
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
  final _finished = <String, Set<String>>{};
  final DateTime Function() _clock;
  final _dates = <String, String>{};
  final _messages = <(String, String), List<CircleMessage>>{};

  // 以第二人确认时的北京时间归档，跨日续聊不重新计算日期。
  void _openCircle(String bookId) {
    final now = _clock().toUtc();
    final date = _dates.putIfAbsent(
      bookId,
      () =>
          now.add(const Duration(hours: 8)).toIso8601String().substring(0, 10),
    );
    _messages.putIfAbsent(
      (bookId, date),
      () => [
        (
          id: const Uuid().v4(),
          author: '汤圆',
          agent: true,
          fallback: true,
          text: '读完这本书，你最想和对方分享哪一段？',
          time: now,
          replyTo: null,
        ),
      ],
    );
  }

  final _answers = <String, SummonResult>{};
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
  Future<List<ReadingBook>> books() async => List.unmodifiable(
    _room._books.map(
      (b) =>
          _status(b.id).myFinished
              ? ReadingBook(
                b.id,
                b.title,
                b.author,
                b.chapters,
                cover: b.cover,
                status: b.status,
                source: b.source,
                myFinished: true,
              )
              : b,
    ),
  );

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
    if (kind == EntryKind.question) throw ArgumentError('请使用 ask');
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
      ),
    );
    return requestId;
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
    _check(bookId, anchor);
    final items = _room._shared.putIfAbsent(bookId, () => []);
    final previous =
        summonId == null
            ? null
            : items.reversed
                .where(
                  (e) =>
                      e.summonId == summonId &&
                      e.anchor == anchor &&
                      e.authorId == viewerId,
                )
                .firstOrNull;
    if (summonId != null && previous == null) {
      throw const CoreadException(13207, '无法追问');
    }
    if (_duplicate(requestId, ('ask', anchor, passage, text, summonId))) {
      return _room._answers[requestId]!;
    }
    final id = summonId ?? const Uuid().v4();
    final turns = List<ReadingTurn>.unmodifiable([
      ...?previous?.turns,
      (
        q: text,
        a: previous == null ? '读到这里，哪一个细节让你停了下来？' : '带着这个问题再读一遍，看看你的感受有没有变化。',
      ),
    ]);
    items.add(
      ReadingEntry(
        requestId,
        anchor,
        viewerId,
        _second ? '小屿' : '阿澄',
        EntryKind.question,
        text,
        turns: turns,
        summonId: id,
        createdAt: DateTime.now(),
      ),
    );
    return _room._answers[requestId] = (
      summonId: id,
      turns: turns,
      fallback: true,
    );
  }

  ReadingFinish _status(String bookId) {
    final done = _room._finished[bookId] ?? const <String>{};
    return (
      myFinished: done.contains(viewerId),
      bothFinished: done.length == 2,
    );
  }

  @override
  Future<ReadingFinish> finish(String bookId) async {
    final index = _room._books.indexWhere((b) => b.id == bookId);
    final b = _room._books[index];
    if (b.status == BookStatus.archived) throw StateError('已归档');
    _room._finished.putIfAbsent(bookId, () => {}).add(viewerId);
    final state = _status(bookId);
    if (state.bothFinished && b.status != BookStatus.finished) {
      _room._openCircle(bookId);
      _room._books[index] = ReadingBook(
        b.id,
        b.title,
        b.author,
        b.chapters,
        status: BookStatus.finished,
        source: b.source,
        cover: b.cover,
      );
    }
    return state;
  }

  List<CircleMessage> _circle(String bookId, String date) {
    final items = _room._messages[(bookId, date)];
    if (!_status(bookId).bothFinished || items == null) {
      throw const CoreadException(13208, '读书会节点不可用');
    }
    return items;
  }

  @override
  Future<String> sendCircle(
    String bookId,
    String text,
    String requestId, {
    required String date,
  }) async {
    final items = _circle(bookId, date);
    if (text.trim().isEmpty) {
      throw const CoreadException(13209, '请输入发言');
    }
    if (!_duplicate(requestId, ('circle', bookId, date, text))) {
      final time = _room._clock().toUtc();
      final now =
          time.isAfter(items.last.time)
              ? time
              : items.last.time.add(const Duration(microseconds: 1));
      items.add((
        agent: false,
        fallback: false,
        id: requestId,
        author: _second ? '小屿' : '阿澄',
        text: text,
        time: now,
        replyTo: null,
      ));
      items.add((
        id: const Uuid().v4(),
        author: '汤圆',
        agent: true,
        fallback: true,
        text: '读到那里时，什么细节让你停了下来？',
        time: now.add(const Duration(microseconds: 1)),
        replyTo: requestId,
      ));
    }
    return requestId;
  }

  @override
  Future<CircleDelta> circleSync(
    String bookId,
    String? since, {
    String? date,
  }) async {
    final finish = _status(bookId);
    final day = date ?? _room._dates[bookId];
    if (day == null) {
      return (
        finish: finish,
        date: null,
        items: <CircleMessage>[],
        nextCursor: null,
        hasMore: false,
      );
    }
    final items = _circle(bookId, day);
    final prefix = '$bookId/$day/';
    final start =
        since == null
            ? 0
            : since.startsWith(prefix)
            ? int.tryParse(since.substring(prefix.length))
            : null;
    if (start == null || start < 0 || start > items.length) {
      throw const CoreadException(13205, '游标失效');
    }
    final page = items.skip(start).take(10).toList();
    final end = start + page.length;
    return (
      finish: finish,
      date: day,
      items: page,
      nextCursor: '$prefix$end',
      hasMore: end < items.length,
    );
  }
}
