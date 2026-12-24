import 'dart:async';
import 'package:file_selector/file_selector.dart';
import 'package:lome/pages/coread_create_page.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lome/services/coread_book.dart';
import 'package:lome/services/coread_service.dart';
import 'package:lome/widgets/coread_widgets.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/pages/coread_shelf_page.dart';
import 'package:lome/services/coread_session.dart';
import 'package:lome/widgets/app_state_view.dart';

class UnstableService implements CoreadService {
  final source = DemoReadingRoom().client();
  final loading = Completer<List<ReadingBook>>();
  bool offline = true;
  bool expire = false;
  final cursors = <String?>[];
  bool lostResponse = true;
  @override
  String get viewerId => source.viewerId;
  @override
  String get firstAuthorId => source.firstAuthorId;
  @override
  String? lastAnchor(String bookId) => source.lastAnchor(bookId);
  @override
  Future<List<ReadingBook>> books() =>
      loading.isCompleted ? source.books() : loading.future;
  @override
  Future<ReadingDelta> sync(String bookId, String? since, String anchor) async {
    cursors.add(since);
    if (offline) throw TimeoutException('离线');
    if (expire && since != null) {
      expire = false;
      throw const CoreadException(13205, '游标失效');
    }
    return source.sync(bookId, since, anchor);
  }

  @override
  Future<String> write(
    String bookId,
    String anchor,
    EntryKind kind,
    String text,
    String requestId,
  ) async {
    final id = await source.write(bookId, anchor, kind, text, requestId);
    if (lostResponse) {
      lostResponse = false;
      throw TimeoutException('响应丢失');
    }
    return id;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> tapLabel(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    const fonts = [
      'NotoSansSC-Regular.ttf',
      'NotoSansSC-Medium.ttf',
      'NotoSansSC-SemiBold.ttf',
      'NotoSansSC-Bold.ttf',
    ];
    final manifest = const StandardMessageCodec().encodeMessage({
      for (final f in fonts)
        f: [
          {'asset': f},
        ],
    });
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (data) async {
      final asset = utf8.decode(
        data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      if (asset == 'AssetManifest.bin') return manifest;
      return fonts.contains(asset) ? ByteData(0) : null;
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
  });

  testWidgets('加载失败可重试，离线保留正文，提交丢失响应重试不重复', (tester) async {
    final service = UnstableService();
    await tester.pumpWidget(
      MaterialApp(home: CoreadShelfPage(service: service)),
    );
    expect(find.byType(AppStateView), findsOneWidget);
    service.loading.completeError(TimeoutException('加载失败'));
    await tester.pumpAndSettle();
    await tapLabel(tester, '重试');
    await tapLabel(tester, '等潮水来');
    expect(find.textContaining('车窗外'), findsOneWidget);
    service.offline = false;
    await tapLabel(tester, '同步失败，点此重试');
    expect(find.textContaining('TA 召唤汤圆问了'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '重试这条');
    await tapLabel(tester, '发表批注');
    expect(find.text('重试这条'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tapLabel(tester, '发表批注');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.text('重试这条'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
  });

  testWidgets('A 第八章提问，B 在第三章只见角标，点按定位并验证批注与笔记', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final room = DemoReadingRoom(seed: false);
    final a = room.client(), b = room.client(second: true);
    await a.create(
      '两个人的书',
      '',
      List.generate(
        8,
        (i) => ReadingChapter('第${i + 1}章', ['段落${i + 1}', '另一段']),
      ),
      fromTxt: true,
      requestId: 'new',
    );
    final book = (await a.books()).single;
    final p = book.anchor(2, 0), q = book.anchor(7, 1);
    await b.sync(book.id, null, p);
    await tester.pumpWidget(MaterialApp(home: CoreadShelfPage(service: b)));
    await tester.pumpAndSettle();
    await tapLabel(tester, '两个人的书');
    expect(find.text('段落3'), findsOneWidget);
    await a.ask(book.id, q, '另一段', '这段讲了什么？', 'ask');
    await a.write(book.id, q, EntryKind.comment, '这一段很有趣', 'a1');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('这段讲了什么？'), findsNothing);
    expect(find.byType(Dialog), findsNothing);
    expect(b.lastAnchor(book.id), p);
    await tapLabel(tester, 'TA 召唤汤圆问了“这段讲了什么？”');
    expect(b.lastAnchor(book.id), q);
    expect(find.text('这段讲了什么？'), findsOneWidget);
    expect(find.text('阿澄'), findsOneWidget);
    final strip = tester.widget<Container>(
      find
          .descendant(
            of: find.byWidgetPredicate(
              (w) => w is ReadingEntryTile && w.entry.kind == EntryKind.comment,
            ),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(
      (strip.decoration as BoxDecoration).color,
      AppColors.babyBlue.withValues(alpha: 0.85),
    );
    await tester.enterText(find.byType(TextField), '我也喜欢');
    final send = find.text('发表批注');
    await tester.ensureVisible(send);
    for (var i = 0; i < 3; i++) {
      await tester.tap(send);
    }
    await tester.pumpAndSettle();
    expect(find.text('你们在这段相遇了'), findsOneWidget);
    expect(find.text('我也喜欢'), findsOneWidget);
    await tapLabel(tester, '私有笔记');
    expect(find.textContaining('agent 可获取'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '只给自己');
    await tapLabel(tester, '保存笔记');
    expect(find.textContaining('仅自己 · 只给自己'), findsOneWidget);
    final other = await a.sync(book.id, null, q);
    expect(other.items.where((e) => e.text == '我也喜欢').length, 1);
    expect(other.items.any((e) => e.text == '只给自己'), isFalse);
    expect(other.myNotes, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
  });

  test('TXT 文件按 UTF-8 和体积验证，保留稳定段落', () async {
    XFile file(List<int> bytes, {String name = '书.TXT'}) =>
        XFile.fromData(Uint8List.fromList(bytes), name: name, path: name);
    final text = await readCoreadTxt(
      file(utf8.encode('\uFEFF第一章\r\n一\r\n\r\n二')),
    );
    expect(splitReadingText(text).single.paragraphs, ['一', '二']);
    await expectLater(readCoreadTxt(file([255])), throwsFormatException);
    await expectLater(
      readCoreadTxt(file([65], name: '伪装.pdf')),
      throwsFormatException,
    );
    await expectLater(
      readCoreadTxt(file(Uint8List(1024 * 1024 + 1))),
      throwsFormatException,
    );
  });

  testWidgets('书架三栏、空态、加书入口与保存连点三次仅一本', (tester) async {
    final service = DemoReadingRoom(seed: false).client();
    await tester.pumpWidget(
      MaterialApp(home: CoreadShelfPage(service: service)),
    );
    await tester.pumpAndSettle();
    for (final tab in ['读完', '归档', '在读']) {
      await tapLabel(tester, tab);
      expect(find.text('这里还没有书'), findsOneWidget);
    }
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(tester.getCenter(find.text('加书')));
    }
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '试读');
    await tester.enterText(find.byType(TextField).last, '第一章\n一\n\n二');
    final save = find.text('加入书架');
    await tester.ensureVisible(save);
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(tester.getCenter(save));
    }
    await tester.pumpAndSettle();
    expect((await service.books()).single.title, '试读');
    expect(find.text('共读书架'), findsOneWidget);
  });

  test('C6.3 共享问答解析 turns，拒绝混入私有笔记', () {
    final row = {
      'annotationId': 'q1',
      'anchorId': 'b7:1:0',
      'authorId': 'b',
      'authorName': '小屿',
      'kind': 'agent_question',
      'summonId': 's',
      'content': jsonEncode({
        'turns': [
          {'q': '读到哪里？', 'a': '灯塔。'},
        ],
      }),
    };
    final item = ReadingEntry.fromShared(row);
    expect(item.text, '读到哪里？');
    expect(item.turns.single.a, '灯塔。');
    expect(
      () => ReadingEntry.fromShared({...row, 'kind': 'note'}),
      throwsFormatException,
    );
  });

  test('锚点文档的五个输入与客户端切分一致', () {
    final cases = {
      '第一章 雨\n伞': [
        ['伞'],
      ],
      '第一章\n甲\n第二章：风\n乙': [
        ['甲'],
        ['乙'],
      ],
      '甲\n\n　\n\n乙': [
        ['甲', '乙'],
      ],
      '甲\r\n乙': [
        ['甲\n乙'],
      ],
      '第1章\n第2章\n甲': [
        ['甲'],
      ],
    };
    for (final item in cases.entries) {
      expect(
        splitReadingText(item.key).map((c) => c.paragraphs).toList(),
        item.value,
      );
    }
  });

  test('游标过期只重拉一次，笔记在增量省略时保留且不重复', () async {
    final service =
        UnstableService()
          ..offline = false
          ..lostResponse = false;
    final session = ReadingSession(
      (await service.source.books()).first,
      service,
    );
    addTearDown(session.dispose);
    await session.refresh();
    await session.submit(session.anchor, EntryKind.note, '自己的笔记', 'a1');
    expect(session.at(session.anchor).length, 2);
    await session.refresh();
    expect(session.at(session.anchor).last.text, '自己的笔记');
    service.expire = true;
    await session.refresh();
    expect(service.cursors, [null, '2', '2', null]);
    expect(session.failed, isFalse);
    expect(session.at(session.anchor).length, 2);
    expect(session.remoteQuestion?.id, 'a2');
  });

  test('只翻页或写私有笔记不产生对方位置，双方读完才开会且不写批注', () async {
    final room = DemoReadingRoom(seed: false);
    final a = room.client(), b = room.client(second: true);
    final id = await a.create(
      '灯塔',
      '',
      splitReadingText('甲\n\n乙'),
      fromTxt: false,
      requestId: 'k',
    );
    final here = '$id:0:0', there = '$id:0:1';
    await a.sync(id, null, there);
    await a.write(id, there, EntryKind.note, '自己的笔记', 'note');
    expect((await b.sync(id, null, here)).partnerLastAnchor, isNull);
    final done = await a.finish(id);
    expect(await a.finish(id), done);
    final page = await b.sync(id, null, here);
    expect(page.partnerLastAnchor, isNull);
    expect(page.items, isEmpty);
    expect(done.bothFinished, isFalse);
    final waiting = await a.circleSync(id, null);
    expect(waiting.finish, (myFinished: true, bothFinished: false));
    expect(waiting.items, isEmpty);
    expect(waiting.date, isNull);
    expect((await b.circleSync(id, null)).finish.myFinished, isFalse);
    await expectLater(
      a.sendCircle(id, '提前', 'm', date: '2026-12-24'),
      throwsA(isA<CoreadException>()),
    );
    expect((await b.finish(id)).bothFinished, isTrue);
    final ready = await a.circleSync(id, null);
    expect(ready.finish.bothFinished, isTrue);
    final day = ready.date!;
    expect(ready.items.single.agent, isTrue);
    expect(ready.items.single.replyTo, isNull);
    for (var i = 0; i < 3; i++) {
      await a.sendCircle(id, '书里的灯', 'm', date: day);
    }
    await expectLater(a.sendCircle(id, '变更', 'm', date: day), throwsStateError);
    final messages = await b.circleSync(id, null);
    expect(messages.items.length, 3);
    expect(messages.items.last.replyTo, messages.items[1].id);
    expect((await b.circleSync(id, messages.nextCursor)).items, isEmpty);
    expect((await b.sync(id, null, here)).items, isEmpty);
    expect(page.myNotes, isEmpty);
    expect((await b.books()).single.status, BookStatus.finished);
  });

  test('双端增量跨多页，异页提醒不能改变本人位置', () async {
    final room = DemoReadingRoom();
    final a = room.client(), b = room.client(second: true);
    final session = ReadingSession((await a.books()).first, a);
    addTearDown(session.dispose);
    for (var i = 0; i < 25; i++) {
      await b.write('shore', 'shore:1:0', EntryKind.comment, '内容$i', 'r$i');
    }
    await session.refresh();
    expect(session.at('shore:1:0').length, 26);
    expect(session.anchor, 'shore:0:0');
    expect(session.remoteQuestion, isNotNull);
    session.select((chapter: 1, paragraph: 0));
    await session.refresh();
    expect(session.remoteQuestion, isNull);
    expect(session.at('shore:1:0').length, 26);
  });

  test('切段保留段内换行，跳过空章，拒绝跨书、非规范及越界锚点', () {
    final chapters = splitReadingText(
      '\uFEFF序言\r\n第一章 雨\r\n伞\r\n风\r\n\r\n灯\r\n第二章\rChapter 3: Sun\r晴',
    );
    expect(chapters.length, 3);
    expect(chapters[1].paragraphs, ['伞\n风', '灯']);
    final b = ReadingBook('b7', '书', '', chapters);
    expect(b.locate('b7:1:1'), (chapter: 1, paragraph: 1));
    for (final a in [
      'b:1:1',
      'b7:-1:0',
      'b7:1:2',
      'b7:01:1',
      'b7:3:0',
      'b7:0:0:0',
    ]) {
      expect(b.locate(a), isNull);
    }
    expect(() => chapters[0].paragraphs.clear(), throwsUnsupportedError);
    expect(() => splitReadingText('第一章\n\n'), throwsFormatException);
    expect(() => splitReadingText('字' * 350000), throwsFormatException);
  });

  test('两端独立进度，共享分页 0/10/11、私有隔离及同键重试', () async {
    final room = DemoReadingRoom(seed: false);
    final a = room.client(), b = room.client(second: true);
    await a.create(
      '书',
      '',
      splitReadingText('一\n\n二'),
      fromTxt: false,
      requestId: 'new',
    );
    final book = (await b.books()).single;
    final id = book.id, p = book.anchor(0, 0), q = book.anchor(0, 1);
    expect((await a.sync(id, null, p)).items, isEmpty);
    await a.write(id, p, EntryKind.note, '私密', 'mine');
    for (var i = 0; i < 11; i++) {
      await a.write(id, p, EntryKind.comment, '共享$i', 'id$i');
    }
    await a.write(id, p, EntryKind.comment, '共享0', 'id0');
    await expectLater(
      a.write(id, p, EntryKind.comment, '不同内容', 'id0'),
      throwsStateError,
    );
    await expectLater(
      b.write(id, 'other:0:0', EntryKind.note, '串书', 'n'),
      throwsFormatException,
    );
    final first = await b.sync(id, null, q);
    expect(first.items.length, 10);
    expect(first.hasMore, isTrue);
    expect(first.myNotes, isEmpty);
    expect(first.partnerLastAnchor, p);
    final next = await b.sync(id, first.nextCursor, q);
    expect(next.items.single.text, '共享10');
    expect(next.hasMore, isFalse);
    expect((await b.sync(id, next.nextCursor, q)).items, isEmpty);
    expect((await a.sync(id, null, p)).myNotes.single.text, '私密');
    expect(b.lastAnchor(id), q);
    expect(a.lastAnchor(id), p);
    expect(await DemoReadingRoom(seed: false).client().books(), isEmpty);
  });

  test('追问跨页只留一张卡，访问后新问题重新提醒，不能追问对方的召唤', () async {
    final room = DemoReadingRoom();
    final a = room.client(), b = room.client(second: true);
    final s = ReadingSession((await a.books()).first, a);
    addTearDown(s.dispose);
    await s.refresh();
    s.select((chapter: 1, paragraph: 0));
    await s.refresh();
    s.select((chapter: 0, paragraph: 0));
    await s.refresh();
    expect(s.remoteQuestion, isNull);
    for (var i = 0; i < 12; i++) {
      await b.ask('shore', 'shore:1:0', '灯塔', '继续$i', 'q$i', summonId: 's1');
    }
    await b.ask('shore', 'shore:1:0', '灯塔', '继续11', 'q11', summonId: 's1');
    await s.refresh();
    expect(s.questions.single.turns.length, 14);
    expect(s.at('shore:1:0').single.text, '继续11');
    expect(s.remoteQuestion?.id, 'q11');
    await expectLater(
      a.ask('shore', 'shore:1:0', '灯塔', '越权', 'bad', summonId: 's1'),
      throwsA(isA<CoreadException>()),
    );
  });

  testWidgets('首轮与追问、等对方、双方齐自动进会，发言连点和另一端同步', (tester) async {
    final room = DemoReadingRoom();
    final a = room.client(), b = room.client(second: true);
    await tester.pumpWidget(MaterialApp(home: CoreadShelfPage(service: a)));
    await tester.pumpAndSettle();
    await tapLabel(tester, '等潮水来');
    await tapLabel(tester, '召唤汤圆');
    await tester.enterText(find.byType(TextField), '为什么是末班车？');
    await tapLabel(tester, '发送问题');
    await tapLabel(tester, '继续追问');
    await tester.enterText(find.byType(TextField), '她要去哪里？');
    await tapLabel(tester, '发送问题');
    expect(find.text('为什么是末班车？'), findsOneWidget);
    expect(find.text('她要去哪里？'), findsOneWidget);
    await tapLabel(tester, '读完了');
    await tapLabel(tester, '确认读完');
    expect(find.text('等对方读完'), findsOneWidget);
    await b.finish('shore');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('读书会 · 等潮水来'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '我们也去看海吧。');
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('发送'));
    }
    await tester.pumpAndSettle();
    final circle = await b.circleSync('shore', null);
    expect(circle.items.length, 3);
    expect(find.text('读完这本书，你最想和对方分享哪一段？'), findsOneWidget);
    await b.sendCircle('shore', '好，周末就去。', 'another', date: circle.date!);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('好，周末就去。'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('共读书架'), findsOneWidget);
  });
  test('第二人确认的北京时间定日，重试和隔日续聊不重开、不跨节点', () async {
    var now = DateTime.utc(2026, 12, 23, 15, 59);
    final room = DemoReadingRoom(clock: () => now);
    final a = room.client(), b = room.client(second: true);
    await a.finish('shore');
    now = DateTime.utc(2026, 12, 23, 16, 1);
    await b.finish('shore');
    final first = await a.circleSync('shore', null);
    expect(first.date, '2026-12-24');
    expect(first.items.single.fallback, isTrue);
    now = DateTime.utc(2026, 12, 25);
    await b.finish('shore');
    final replay = await b.circleSync('shore', null);
    expect(replay.items.single.id, first.items.single.id);
    expect(replay.date, first.date);
    await expectLater(
      a.sendCircle('shore', '串日', 'k', date: '2026-12-25'),
      throwsA(isA<CoreadException>()),
    );
    await a.sendCircle('shore', '次日继续', 'k', date: first.date!);
    final delta = await b.circleSync(
      'shore',
      first.nextCursor,
      date: first.date,
    );
    expect(delta.items.map((m) => m.agent), [false, true]);
    expect(delta.items.last.replyTo, delta.items.first.id);
    await expectLater(
      a.circleSync('rain', delta.nextCursor),
      throwsA(isA<CoreadException>()),
    );
  });
}
