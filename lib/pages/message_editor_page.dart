import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lome/services/api_service.dart';
import 'package:lome/services/message_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_dialog.dart';
import 'package:lome/widgets/app_network_image.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:lome/widgets/home_scene_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

const messageEmotions = {
  '幸福': Icons.sentiment_very_satisfied_rounded,
  '愉悦': Icons.sentiment_satisfied_alt_rounded,
  '平静': Icons.sentiment_neutral_rounded,
  '丧丧': Icons.sentiment_dissatisfied_rounded,
  '气恼': Icons.sentiment_very_dissatisfied_rounded,
};

/// 卡纸是本机展示偏好。独立于情绪、正文和拆封记录。
enum MessagePaper {
  light('细碎微光'),
  cloud('云边轻思'),
  white('默然陪伴'),
  grey('灰灰天空');

  const MessagePaper(this.label);
  final String label;

  Color get ink => this == grey ? AppColors.textOnDark : AppColors.homeBackdrop;
  Color get muted => this == grey ? ink : ink.withValues(alpha: .68);
  double get fold => (this == light ? 738 : 698) / 1321;

  Widget sheet({bool folded = false}) => SvgPicture.asset(
    'assets/images/${label}_${folded ? '折起' : '打开'}.svg',
    fit: BoxFit.fill,
    excludeFromSemantics: true,
  );

  static Widget withShadow(Widget child) {
    return Stack(
      children: [
        Positioned.fill(
          top: 24,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(36),
              boxShadow: [
                BoxShadow(
                  color: AppColors.homeBackdrop.withValues(alpha: .18),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }

  static final preferences = SharedPreferences.getInstance()
      .then<SharedPreferences?>((prefs) => prefs, onError: (Object _) => null);
  static String _key(String id) => 'message.paper.$id';

  static MessagePaper lookup(SharedPreferences? prefs, String id) {
    final value = prefs?.get(_key(id));
    return values.firstWhere(
      (paper) => paper.name == value,
      orElse: () => light,
    );
  }

  Future<void> remember(String id) async {
    try {
      final prefs = await preferences;
      await prefs?.setString(_key(id), name);
    } catch (_) {
      // 留言已成功发布，本机偏好存储不可用时仍可正常查看。
    }
  }
}

class NewMessagePage extends StatefulWidget {
  final Map<String, dynamic>? existingMessage;
  const NewMessagePage({super.key, this.existingMessage});

  @override
  State<NewMessagePage> createState() => _NewMessagePageState();
}

class _NewMessagePageState extends State<NewMessagePage> {
  static const _maxImages = 2;
  MessagePaper? _chosenPaper;
  MessagePaper _originalPaper = MessagePaper.light;
  MessagePaper get _paper => _chosenPaper ?? _originalPaper;

  final _textController = TextEditingController();
  final _newImages = <_PickedImage>[];
  late final List<String> _originalUrls;
  late final List<String> _existingUrls;
  String? _selectedEmotionTag;
  bool _isPicking = false;
  bool _isSending = false;
  bool _confirmingDiscard = false;

  int get _totalImages => _existingUrls.length + _newImages.length;
  bool get _busy => _isPicking || _isSending;
  bool get _isEdit => widget.existingMessage != null;
  bool get _hasChanges =>
      _textController.text != (widget.existingMessage?['content'] ?? '') ||
      _selectedEmotionTag != widget.existingMessage?['emotionTag'] ||
      _newImages.isNotEmpty ||
      !listEquals(_originalUrls, _existingUrls);

  @override
  void initState() {
    super.initState();
    final original = widget.existingMessage;
    _textController.text = original?['content'] ?? '';
    _selectedEmotionTag = original?['emotionTag'];
    _originalUrls =
        (original?['images'] as List? ?? [])
            .whereType<String>()
            .where((url) => url.isNotEmpty)
            .toList();
    _existingUrls = [..._originalUrls];
    final id = original?['id'] ?? original?['_id'];
    if (id is String && id.isNotEmpty) {
      MessagePaper.preferences.then((prefs) {
        if (mounted) {
          setState(() => _originalPaper = MessagePaper.lookup(prefs, id));
        }
      });
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_busy || _totalImages >= _maxImages) return;
    setState(() => _isPicking = true);
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );
      if (image == null || !mounted) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      if (bytes.length > ApiService.maxUploadBytes) {
        AppToast.warning(
          context,
          '图片过大，请选择不超过 ${ApiService.maxUploadBytes ~/ 1024 ~/ 1024} MB 的图片',
        );
        return;
      }
      final mime = switch (bytes) {
        [0xff, 0xd8, 0xff, ...] => 'image/jpeg',
        [0x89, 0x50, 0x4e, 0x47, ...] => 'image/png',
        [0x47, 0x49, 0x46, 0x38, ...] => 'image/gif',
        [0x52, 0x49, 0x46, 0x46, _, _, _, _, 0x57, 0x45, 0x42, 0x50, ...] =>
          'image/webp',
        _
            when image.mimeType == 'image/heic' ||
                image.name.toLowerCase().endsWith('.heic') =>
          'image/heic',
        _ => null,
      };
      if (mime == null) {
        AppToast.warning(context, '暂不支持这种图片格式');
        return;
      }
      setState(() => _newImages.add(_PickedImage(bytes, mime)));
    } catch (_) {
      if (mounted) AppToast.error(context, '图片读取失败，请重新选择');
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _publishMessage() async {
    if (_busy ||
        _confirmingDiscard ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final content = _textController.text.trim();
    if (content.isEmpty && _totalImages == 0) {
      AppToast.warning(context, '请写下你想说的话或添加图片');
      return;
    }
    setState(() => _isSending = true);
    try {
      final images = [..._existingUrls];
      for (final image in _newImages) {
        if (image.fileId == null) {
          final upload = await ApiService.uploadImage(
            imageBytes: image.bytes,
            folder: 'messages',
            mimeType: image.mimeType,
            fileName: 'message.${image.mimeType.split('/').last}',
          );
          if (!mounted) return;
          final fileId = upload['data']?['fileId'];
          if (upload['code'] != 0 || fileId is! String || fileId.isEmpty) {
            AppToast.error(context, upload['message'] ?? '图片上传失败，请重试');
            return;
          }
          image.fileId = fileId;
        }
        images.add(image.fileId!);
      }

      final original = widget.existingMessage;
      final response =
          original == null
              ? await MessageService.create(
                content: content,
                images: images,
                emotionTag: _selectedEmotionTag,
              )
              : await MessageService.update(
                messageId: original['id'] ?? original['_id'] ?? '',
                content: content,
                images: images,
                emotionTag: _selectedEmotionTag,
              );
      if (!mounted) return;
      if (response['code'] != 0) {
        AppToast.error(context, response['message'] ?? '操作失败，请重试');
        return;
      }
      final data = response['data'];
      final id =
          original?['id'] ??
          original?['_id'] ??
          (data is Map ? data['messageId'] ?? data['id'] : null);
      if (id is String && id.isNotEmpty && _chosenPaper != null) {
        await _paper.remember(id);
        if (!mounted) return;
      }
      AppToast.success(context, _isEdit ? '编辑成功' : '发布成功');
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) AppToast.error(context, '网络异常，请稍后重试');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _requestExit() async {
    if (_busy ||
        _confirmingDiscard ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    if (_hasChanges) {
      _confirmingDiscard = true;
      final discard = await AppDialog.confirm(
        context,
        title: '放弃编辑？',
        content: '离开后，本次修改将丢失。',
        cancelText: '继续编辑',
        confirmText: '放弃',
        destructive: true,
      );
      _confirmingDiscard = false;
      if (!mounted || !discard) return;
    }
    Navigator.of(context).pop();
  }

  Widget _editableImage(
    MessageImageThumbnail thumbnail,
    VoidCallback onRemove,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IgnorePointer(ignoring: _busy, child: thumbnail),
        const SizedBox(height: AppTextStyles.spacingXS),
        AppButton(
          label: '移除',
          icon: Icons.close,
          size: AppButtonSize.small,
          variant: AppButtonVariant.ghost,
          onPressed: _busy ? null : onRemove,
        ),
      ],
    );
  }

  Widget _buildImages() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('图片（$_totalImages/$_maxImages）', style: AppTextStyles.cardTitle),
          const SizedBox(height: AppTextStyles.spacingS),
          Wrap(
            spacing: AppTextStyles.spacingM,
            runSpacing: AppTextStyles.spacingS,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final url in _existingUrls)
                _editableImage(
                  MessageImageThumbnail.network(url),
                  () => setState(() => _existingUrls.remove(url)),
                ),
              for (final image in _newImages)
                _editableImage(
                  MessageImageThumbnail.memory(image.bytes),
                  () => setState(() => _newImages.remove(image)),
                ),
              if (_totalImages < _maxImages)
                AppButton(
                  label: '添加图片',
                  icon: Icons.add_photo_alternate_outlined,
                  variant: AppButtonVariant.secondary,
                  size: AppButtonSize.medium,
                  loading: _isPicking,
                  onPressed: _busy ? null : _pickImage,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWritingPaper() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: MessagePaper.withShadow(
          AspectRatio(
            aspectRatio: 1025 / 1321,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _paper.sheet(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 48, 24, 20),
                  child: TextField(
                    controller: _textController,
                    readOnly: _busy,
                    expands: true,
                    minLines: null,
                    maxLines: null,
                    maxLength: 50,
                    textAlignVertical: TextAlignVertical.top,
                    style: AppTextStyles.body.copyWith(
                      color: _paper.ink,
                      fontSize: 17,
                      height: 1.8,
                    ),
                    cursorColor: _paper.ink,
                    decoration: InputDecoration(
                      hintText: '想说的话…',
                      hintStyle: AppTextStyles.body.copyWith(
                        fontSize: 17,
                        color: _paper.muted,
                      ),
                      border: InputBorder.none,
                      filled: false,
                      counterStyle: AppTextStyles.caption.copyWith(
                        color: _paper.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _choice({
    required String label,
    required bool selected,
    required Widget preview,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _busy ? null : onTap,
          child: AnimatedContainer(
            duration: AppMotion.base,
            curve: AppMotion.standard,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: selected ? .18 : 0),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.surface.withValues(alpha: selected ? .8 : 0),
              ),
            ),
            child: Column(
              children: [
                preview,
                const SizedBox(height: AppTextStyles.spacingXS),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textOnDark,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaperOptions() {
    return Semantics(
      container: true,
      label: '选择卡纸',
      child: Row(
        children: [
          for (final paper in MessagePaper.values)
            _choice(
              label: paper.label,
              selected: _paper == paper,
              preview: SizedBox(
                width: 48,
                height: 32,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(child: paper.sheet(folded: true)),
                    if (_paper == paper)
                      Icon(Icons.check_rounded, size: 20, color: paper.ink),
                  ],
                ),
              ),
              onTap: () => setState(() => _chosenPaper = paper),
            ),
        ],
      ),
    );
  }

  Widget _buildEmotionOptions() {
    final original = widget.existingMessage?['emotionTag'];
    final options = {
      ...messageEmotions,
      if (original is String &&
          original.isNotEmpty &&
          !messageEmotions.containsKey(original))
        original: Icons.label_outline,
    };
    return Semantics(
      container: true,
      label: '情绪标签',
      child: Row(
        children: [
          for (final entry in options.entries)
            _choice(
              label: entry.key,
              selected: _selectedEmotionTag == entry.key,
              preview: Icon(entry.value, size: 28, color: AppColors.textOnDark),
              onTap:
                  () => setState(() {
                    _selectedEmotionTag =
                        _selectedEmotionTag == entry.key ? null : entry.key;
                  }),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestExit();
      },
      child: Scaffold(
        backgroundColor: AppColors.homeNight,
        extendBody: keyboardInset == 0,
        bottomNavigationBar: Padding(
          padding: EdgeInsets.only(bottom: keyboardInset),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.symmetric(
              horizontal: AppTextStyles.spacingM,
              vertical: AppTextStyles.spacingS,
            ),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: AppButton(
                  label: _isEdit ? '保存修改' : '发布留言',
                  icon: Icons.send_outlined,
                  size: AppButtonSize.medium,
                  expand: true,
                  loading: _isSending,
                  onPressed: _busy ? null : _publishMessage,
                ),
              ),
            ),
          ),
        ),
        body: Stack(
          children: [
            // 背景：与主页场景共用的夜色背景层。
            const HomeSceneBackground(),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTextStyles.spacingM,
                    ),
                    children: [
                      AppPageHeader(
                        title: _isEdit ? '编辑留言' : '新留言',
                        onBack: _requestExit,
                        bottomGap: AppTextStyles.spacingS,
                      ),
                      _buildWritingPaper(),
                      const SizedBox(height: 12),
                      AppCard(
                        color: AppColors.homeNight.withValues(alpha: .82),
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          children: [
                            _buildPaperOptions(),
                            const SizedBox(height: AppTextStyles.spacingXS),
                            _buildEmotionOptions(),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTextStyles.spacingM),
                      _buildImages(),
                      const SizedBox(height: AppTextStyles.spacingM),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickedImage {
  _PickedImage(this.bytes, this.mimeType);
  final Uint8List bytes;
  final String mimeType;
  String? fileId;
}

/// 留言附件在编辑页、列表和详情中使用相同的缩略图和大图预览。
class MessageImageThumbnail extends StatelessWidget {
  const MessageImageThumbnail.network(String url, {super.key, this.size = 96})
    : _url = url,
      _bytes = null;
  const MessageImageThumbnail.memory(
    Uint8List bytes, {
    super.key,
    this.size = 96,
  }) : _bytes = bytes,
       _url = null;

  final String? _url;
  final Uint8List? _bytes;
  final double size;

  Widget _image(BoxFit fit) {
    Widget failed(BuildContext context, Object error, StackTrace? stackTrace) =>
        const Center(
          child: Icon(Icons.broken_image_outlined, color: AppColors.secondary),
        );
    final bytes = _bytes;
    if (bytes != null) {
      return Image.memory(bytes, fit: fit, errorBuilder: failed);
    }
    return AppNetworkImage(
      _url!,
      fit: fit,
      errorBuilder: failed,
      loadingBuilder:
          (_, child, progress) =>
              progress == null
                  ? child
                  : const Center(
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.secondary,
                      ),
                    ),
                  ),
    );
  }

  void _preview(BuildContext context) {
    if (ModalRoute.of(context)?.isCurrent == false) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder:
            (previewContext) => Scaffold(
              backgroundColor: AppColors.homeBackdrop,
              body: SafeArea(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          // 连点缩略图时，进场中的第二次点击不应关闭大图。
                          final route = ModalRoute.of(previewContext);
                          if (route?.animation?.isCompleted == true) {
                            Navigator.of(previewContext).pop();
                          }
                        },
                        child: InteractiveViewer(
                          minScale: 0.5,
                          maxScale: 4,
                          child: IgnorePointer(child: _image(BoxFit.contain)),
                        ),
                      ),
                    ),
                    Positioned(
                      top: AppTextStyles.spacingM,
                      left: AppTextStyles.spacingM,
                      child: AppButton(
                        label: '关闭',
                        icon: Icons.close,
                        size: AppButtonSize.small,
                        variant: AppButtonVariant.secondary,
                        onPressed: () => Navigator.of(previewContext).pop(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '查看大图',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _preview(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTextStyles.spacingS),
          child: SizedBox.square(
            dimension: size,
            child: ColoredBox(
              color: AppColors.sand,
              // Web 跨域图片可能使用 HTML 元素，让外层统一接收点击。
              child: IgnorePointer(child: _image(BoxFit.cover)),
            ),
          ),
        ),
      ),
    );
  }
}
