import 'dart:convert';

enum BookStatus { reading, finished, archived }

class ReadingChapter {
  ReadingChapter(this.title, Iterable<String> text)
    : paragraphs = List.unmodifiable(text) {
    if (paragraphs.isEmpty || paragraphs.any((p) => p.trim().isEmpty)) {
      throw const FormatException('章节需要正文');
    }
  }
  final String title;
  final List<String> paragraphs;
}

/// 仅在建书时切段。两端拿到同一份章节快照，排版不参与编号。
List<ReadingChapter> splitReadingText(String text) {
  if (utf8.encode(text).length > 1024 * 1024) {
    throw const FormatException('正文请控制在 1 MiB 以内');
  }
  final heading = RegExp(
    r'^(?:第[〇零一二三四五六七八九十百千万两0-9]+[卷篇章节回部]|chapter\s+[0-9]+)(?:\s.*|[：:].*)?$',
    caseSensitive: false,
  );
  final result = <ReadingChapter>[];
  var title = '正文';
  final paragraphs = <String>[];
  final lines = <String>[];
  void flushParagraph() {
    if (lines.isEmpty) return;
    paragraphs.add(lines.join('\n'));
    lines.clear();
  }

  void flushChapter() {
    flushParagraph();
    if (paragraphs.isEmpty) return;
    result.add(ReadingChapter(title, paragraphs));
    paragraphs.clear();
  }

  for (final raw in const LineSplitter().convert(
    text.replaceFirst(RegExp('^\uFEFF'), ''),
  )) {
    final line = raw.trim();
    if (line.isEmpty) {
      flushParagraph();
    } else if (heading.hasMatch(line)) {
      flushChapter();
      title = line;
    } else {
      lines.add(line);
    }
  }
  flushChapter();
  if (result.isEmpty) throw const FormatException('请填写正文，章节标题下需要有内容');
  return List.unmodifiable(result);
}

typedef ReadingPosition = ({int chapter, int paragraph});

class ReadingBook {
  ReadingBook(
    this.id,
    this.title,
    this.author,
    Iterable<ReadingChapter> chapters, {
    this.status = BookStatus.reading,
    this.cover,
    this.myFinished = false,
    this.source = 'manual',
  }) : chapters = List.unmodifiable(chapters) {
    if (id.isEmpty || id.contains(':') || this.chapters.isEmpty) {
      throw const FormatException('书目或章节无效');
    }
  }

  final String id;
  final String title;
  final String author;
  final List<ReadingChapter> chapters;
  final BookStatus status;
  final bool myFinished;
  final String? cover;
  final String source;

  String anchor(int chapter, int paragraph) => '$id:$chapter:$paragraph';

  ReadingPosition? locate(String? anchorId) {
    final parts = anchorId?.split(':');
    if (parts == null || parts.length != 3 || parts.first != id) return null;
    final c = int.tryParse(parts[1]);
    final p = int.tryParse(parts[2]);
    if (c == null ||
        p == null ||
        c < 0 ||
        c >= chapters.length ||
        p < 0 ||
        p >= chapters[c].paragraphs.length ||
        anchor(c, p) != anchorId) {
      return null;
    }
    return (chapter: c, paragraph: p);
  }
}
