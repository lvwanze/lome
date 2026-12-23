import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:lome/services/coread_book.dart';
import 'package:lome/services/coread_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:uuid/uuid.dart';

Future<String> readCoreadTxt(XFile file) async {
  if (!file.name.toLowerCase().endsWith('.txt')) {
    throw const FormatException('请选择 TXT 文件');
  }
  if (await file.length() > 1024 * 1024) {
    throw const FormatException('请选择不超过 1 MiB 的 TXT');
  }
  try {
    return utf8.decode(await file.readAsBytes());
  } on FormatException {
    throw const FormatException('请选择 UTF-8 编码的 TXT');
  }
}

class CoreadCreatePage extends StatefulWidget {
  const CoreadCreatePage({super.key, required this.service});
  final CoreadService service;
  @override
  State<CoreadCreatePage> createState() => _CoreadCreatePageState();
}

class _CoreadCreatePageState extends State<CoreadCreatePage> {
  final title = TextEditingController(),
      author = TextEditingController(),
      body = TextEditingController();
  bool busy = false, fromTxt = false;
  String? requestId;
  int? importedChapters;

  @override
  void dispose() {
    title.dispose();
    author.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    if (busy || saved) return;
    setState(() => busy = true);
    try {
      const type = XTypeGroup(
        label: 'TXT',
        extensions: ['txt'],
        uniformTypeIdentifiers: ['public.plain-text'],
        mimeTypes: ['text/plain'],
      );
      final file = await openFile(acceptedTypeGroups: [type]);
      if (file == null || !mounted) return;
      final text = await readCoreadTxt(file);
      final chapters = splitReadingText(text);
      if (!mounted) return;
      body.text = text;
      if (title.text.isEmpty) {
        title.text = file.name.replaceFirst(
          RegExp(r'\.txt$', caseSensitive: false),
          '',
        );
      }
      fromTxt = true;
      importedChapters = chapters.length;
      requestId = null;
    } on FormatException catch (e) {
      if (mounted) {
        AppToast.error(context, e.message);
      }
    } catch (_) {
      if (mounted) AppToast.error(context, '无法读取文件，请重新选择');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _save() async {
    if (busy || saved) return;
    setState(() => busy = true);
    try {
      if (title.text.trim().isEmpty) throw const FormatException('请填写书名');
      final chapters = splitReadingText(body.text);
      await widget.service
          .create(
            title.text.trim(),
            author.text.trim(),
            chapters,
            fromTxt: fromTxt,
            requestId: requestId ??= const Uuid().v4(),
          )
          .timeout(const Duration(seconds: 10));
      if (mounted) {
        saved = true;
        Navigator.pop(context, true);
      }
    } on FormatException catch (e) {
      if (mounted) AppToast.error(context, e.message);
    } catch (_) {
      if (mounted) AppToast.error(context, '添加失败，内容已保留，请重试');
    } finally {
      if (mounted && !saved) setState(() => busy = false);
    }
  }

  bool saved = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      title: Text('添加书目', style: AppTextStyles.title),
      backgroundColor: AppColors.background,
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          '可手动输入或导入 UTF-8 文本，最多 1 MiB。章节标题单独一行，空行分段。',
          style: AppTextStyles.body,
        ),
        const SizedBox(height: 16),
        AppButton(
          label: '选择 TXT',
          icon: Icons.upload_file,
          size: AppButtonSize.medium,
          onPressed: busy || body.text.isNotEmpty ? null : _import,
        ),
        const SizedBox(height: AppTextStyles.spacingM),
        if (body.text.isNotEmpty)
          Text(
            importedChapters == null
                ? '清空正文后可重新选择文件'
                : '已识别 $importedChapters 章 · 清空正文可重新导入',
            style: AppTextStyles.caption,
          ),
        const SizedBox(height: AppTextStyles.spacingS),
        TextField(
          controller: title,
          style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
          enabled: !busy,
          onChanged: (_) => requestId = null,
          decoration: const InputDecoration(labelText: '书名'),
        ),
        TextField(
          controller: author,
          style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
          enabled: !busy,
          onChanged: (_) => requestId = null,
          decoration: const InputDecoration(labelText: '作者（选填）'),
        ),
        TextField(
          controller: body,
          style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
          enabled: !busy,
          minLines: 6,
          maxLines: 12,
          onChanged:
              (text) => setState(() {
                requestId = null;
                importedChapters = null;
                if (text.isEmpty) fromTxt = false;
              }),
          decoration: const InputDecoration(
            labelText: '正文',
            hintText: '第一章 出发\n列车开往海边。\n\n天慢慢亮了。',
          ),
        ),
        const SizedBox(height: 24),
        AppButton(label: '加入书架', loading: busy, onPressed: _save),
      ],
    ),
  );
}
