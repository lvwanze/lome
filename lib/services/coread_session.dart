import 'dart:async';
import 'package:flutter/foundation.dart';
import 'coread_book.dart';
import 'coread_service.dart';

/// 单本书的增量视图。翻页只改变本端位置，远端进度永不驱动翻页。
class ReadingSession extends ChangeNotifier {
  ReadingSession(this.book, this.service) {
    finish = (
      myFinished: book.myFinished || book.status == BookStatus.finished,
      bothFinished: book.status == BookStatus.finished,
    );
    position =
        book.locate(service.lastAnchor(book.id)) ?? (chapter: 0, paragraph: 0);
  }
  final ReadingBook book;
  final CoreadService service;
  late ReadingPosition position;
  String get anchor => book.anchor(position.chapter, position.paragraph);
  String? _cursor;
  ReadingPosition? partner;
  bool failed = false;
  ReadingFinish finish = (myFinished: false, bothFinished: false);
  final _threads = <(String, String, String), ReadingEntry>{};
  bool _closed = false;
  Future<void>? _pending;
  bool _again = false;
  final _entries = <(bool, String), ReadingEntry>{};
  bool get initialLoading => _cursor == null && !failed;
  Future<void> ensureLoaded() =>
      _pending ?? (_cursor == null ? refresh() : Future.value());

  void _add(ReadingEntry entry) {
    final isNote = entry.kind == EntryKind.note;
    if (isNote && entry.authorId != service.viewerId) return;
    final key = (isNote, entry.id);
    if (book.locate(entry.anchor) == null || _entries.containsKey(key)) return;
    if (entry.kind == EntryKind.question) {
      final thread = (entry.anchor, entry.authorId, entry.summonId!);
      final old = _threads[thread];
      if (old != null) {
        if (old.turns.length >= entry.turns.length) return;
        _entries.remove((false, old.id));
        _at[old.anchor]!.remove(old);
        _visited.remove(old.id);
      }
      _threads[thread] = entry;
    }
    _entries[key] = entry;
    _at.putIfAbsent(entry.anchor, () => []).add(entry);
    if (entry.anchor == anchor && entry.kind == EntryKind.question) {
      _visited.add(entry.id);
    }
  }

  /// 写入回执可能先于轮询返回。私有笔记只在首屏下发，按服务端 ID 合并。
  Future<void> submit(
    String atAnchor,
    EntryKind kind,
    String text,
    String requestId, {
    String? summonId,
  }) async {
    final pos = book.locate(atAnchor);
    if (pos == null) {
      throw const FormatException('无效批注');
    }
    if (kind == EntryKind.question) {
      await service
          .ask(
            book.id,
            atAnchor,
            book.chapters[pos.chapter].paragraphs[pos.paragraph],
            text,
            requestId,
            summonId: summonId,
          )
          .timeout(const Duration(seconds: 12));
      await refresh();
      return;
    }
    final id = await service
        .write(book.id, atAnchor, kind, text, requestId)
        .timeout(const Duration(seconds: 10));
    if (_closed) return;
    if (kind == EntryKind.note) {
      _add(ReadingEntry(id, atAnchor, service.viewerId, '自己', kind, text));
      notifyListeners();
    } else {
      await refresh();
    }
  }

  final _at = <String, List<ReadingEntry>>{};
  List<ReadingEntry> at(String id) => _at[id] ?? const [];

  List<ReadingEntry> get questions {
    final items =
        _entries.values.where((e) => e.kind == EntryKind.question).toList();
    items.sort((a, b) {
      final x = book.locate(a.anchor)!, y = book.locate(b.anchor)!;
      final order = x.chapter.compareTo(y.chapter);
      return order == 0 ? x.paragraph.compareTo(y.paragraph) : order;
    });
    return items;
  }

  ReadingEntry? get remoteQuestion {
    for (final e in _entries.values.toList().reversed) {
      if (e.kind == EntryKind.question &&
          e.authorId != service.viewerId &&
          e.anchor != anchor &&
          !_visited.contains(e.id)) {
        return e;
      }
    }
    return null;
  }

  final _visited = <String>{};
  void select(ReadingPosition next) {
    if (_closed ||
        book.locate(book.anchor(next.chapter, next.paragraph)) == null) {
      return;
    }
    position = next;
    _visited.addAll(
      at(anchor).where((e) => e.kind == EntryKind.question).map((e) => e.id),
    );
    notifyListeners();
    unawaited(refresh());
  }

  Future<void> refresh({bool periodic = false}) {
    if (_closed) return Future.value();
    if (_pending != null) {
      // 慢网下不积压定时请求，翻页和主动写入仍需补拉一次。
      if (!periodic) _again = true;
      return _pending!;
    }
    return _pending = _pull().whenComplete(() => _pending = null);
  }

  Future<void> _pull() async {
    var restarted = false;
    final seen = <String>{};
    try {
      do {
        _again = false;
        late final ReadingDelta page;
        try {
          page = await service
              .sync(book.id, _cursor, anchor)
              .timeout(const Duration(seconds: 10));
        } on CoreadException catch (e) {
          if (_closed) return;
          if (e.code != 13205 || restarted || _cursor == null) rethrow;
          // 仅重置一次。保留可读内容，重拉时用各通道的 ID 去重。
          restarted = true;
          _cursor = null;
          seen.clear();
          _again = true;
          continue;
        }
        if (_closed) return;
        if (page.hasMore &&
            (page.nextCursor == _cursor || !seen.add(page.nextCursor))) {
          throw StateError('游标未前进');
        }
        for (final entry in page.items) {
          if (entry.kind != EntryKind.note) _add(entry);
        }
        if (_cursor == null) {
          for (final note in page.myNotes) {
            if (note.kind == EntryKind.note) _add(note);
          }
        }
        partner = book.locate(page.partnerLastAnchor);
        _cursor = page.nextCursor;
        failed = false;
        if (page.hasMore) _again = true;
        // 等待期间从读书会接口取状态，不依赖批注页是否有新消息。
        if (!page.hasMore && finish.myFinished && !finish.bothFinished) {
          final circle = await service
              .circleSync(book.id, null)
              .timeout(const Duration(seconds: 10));
          if (_closed) return;
          if (circle.finish.bothFinished) finish = circle.finish;
        }
      } while (_again);
    } on CoreadException catch (e) {
      if (e.code == 4001 || e.code == 13003 || e.code == 13201) {
        _entries.clear();
        _at.clear();
        _visited.clear();
        _threads.clear();
        finish = (myFinished: false, bothFinished: false);
        partner = null;
        _cursor = null;
      }
      failed = true;
    } catch (_) {
      failed = true;
    }
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
