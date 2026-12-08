part of 'trainer_app.dart';

/// Longest video the trainer can add.
const _maxVideoLength = Duration(minutes: 3);

/// Plays [video] full screen.
Future<void> _playVideo(
  BuildContext context,
  ApiVideo video,
  Future<VideoSource> Function(ApiVideo) source,
) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) =>
          _VideoPlayerScreen(title: video.name, source: source(video)),
    ),
  );
}

class _VideoPlayerScreen extends StatefulWidget {
  const _VideoPlayerScreen({required this.title, required this.source});

  final String title;
  final Future<VideoSource> source;

  @override
  State<_VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<_VideoPlayerScreen> {
  VideoPlayerController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final source = await widget.source;
      final controller = source.url.scheme == 'file'
          ? VideoPlayerController.file(File(source.url.toFilePath()))
          : VideoPlayerController.networkUrl(
              source.url,
              httpHeaders: source.headers,
            );
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      controller.addListener(() {
        if (mounted) setState(() {});
      });
      setState(() => _controller = controller);
    } on Object {
      if (mounted) {
        setState(() {
          _error = _t('videos.play_failed', 'Video oynatılamadı.');
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title),
      ),
      body: SafeArea(
        child: Center(
          child: switch ((controller, _error)) {
            (_, final error?) => Text(
              error,
              style: const TextStyle(color: Colors.white70),
            ),
            (null, _) => const CircularProgressIndicator(color: Colors.white),
            (final controller?, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: GestureDetector(
                    onTap: () => controller.value.isPlaying
                        ? controller.pause()
                        : controller.play(),
                    child: AspectRatio(
                      aspectRatio: controller.value.aspectRatio,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          VideoPlayer(controller),
                          if (!controller.value.isPlaying)
                            const Icon(
                              Icons.play_circle_fill_rounded,
                              color: Colors.white70,
                              size: 72,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: VideoProgressIndicator(
                    controller,
                    allowScrubbing: true,
                    colors: VideoProgressColors(
                      playedColor: _lime,
                      bufferedColor: Colors.white24,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ),
              ],
            ),
          },
        ),
      ),
    );
  }
}

/// The trainer's video library: one video per exercise name, shown to every
/// member who has that exercise.
class _VideoLibraryScreen extends StatelessWidget {
  const _VideoLibraryScreen({required this.studio});

  final _Studio studio;

  Future<void> _add(BuildContext context, {String? name}) async {
    final draft = await _showFormSheet<_VideoDraft>(
      context,
      _AddVideoSheet(
        initialName: name,
        suggestions: studio.exercisesWithoutVideo(),
      ),
    );
    if (draft == null || !context.mounted) return;
    final picked = await ImagePicker().pickVideo(
      source: draft.source,
      maxDuration: _maxVideoLength,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (picked == null || !context.mounted) return;
    final uploaded = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _VideoUploadDialog(
        name: draft.name,
        path: picked.path,
        upload: (file, onProgress) =>
            studio.uploadVideo(draft.name, file, onProgress: onProgress),
      ),
    );
    if (uploaded == true && context.mounted) {
      _showSnack(
        context,
        _t(
          'videos.uploaded',
          '{name} videosu eklendi; bu hareketi alan herkes izleyebilir.',
        ).replaceAll('{name}', draft.name),
      );
    }
  }

  Future<void> _delete(BuildContext context, ApiVideo video) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          _t(
            'videos.delete_title',
            '{name} videosu silinsin mi?',
          ).replaceAll('{name}', video.name),
        ),
        content: Text(
          _t(
            'videos.delete_body',
            'Bu hareketi alan üyeler artık videoyu göremez.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_t('common.cancel', 'Vazgeç')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: _danger),
            child: Text(_t('common.delete', 'Sil')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _guard(context, () => studio.deleteVideo(video));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: studio,
      builder: (context, _) {
        final videos = studio.videos;
        final missing = studio.exercisesWithoutVideo();
        return Scaffold(
          backgroundColor: _canvas,
          appBar: AppBar(title: Text(_t('videos.title', 'Hareket videoları'))),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _add(context),
            backgroundColor: _ink,
            foregroundColor: _onInk,
            icon: const Icon(Icons.video_call_rounded),
            label: Text(_t('videos.add', 'Video ekle')),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
            children: [
              _InfoStrip(
                icon: Icons.tips_and_updates_outlined,
                text: _t(
                  'videos.hint',
                  'Videoyu hareketin adıyla kaydet; o hareketi atadığın her '
                      'üye antrenman listesinde ▶ ile izler.',
                ),
              ),
              const SizedBox(height: 16),
              if (videos.isEmpty)
                _DetailInfoCard(
                  icon: Icons.ondemand_video_rounded,
                  title: _t('videos.empty_title', 'Henüz video yok'),
                  detail: _t(
                    'videos.empty_detail',
                    'Bir hareketi çek ya da galeriden seç; en fazla 3 dakika.',
                  ),
                )
              else
                for (final video in videos)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: _radius(16),
                    ),
                    child: ListTile(
                      onTap: () =>
                          _playVideo(context, video, studio.videoSource),
                      leading: Icon(
                        Icons.play_circle_fill_rounded,
                        color: _ink,
                        size: 34,
                      ),
                      title: Text(
                        video.name,
                        style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${(video.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                      trailing: PopupMenuButton<void>(
                        tooltip: _t('videos.actions', 'Video işlemleri'),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            onTap: () => _add(context, name: video.name),
                            child: Text(
                              _t('videos.replace', 'Yeni video ile değiştir'),
                            ),
                          ),
                          PopupMenuItem(
                            onTap: () => _delete(context, video),
                            child: Text(
                              _t('common.delete', 'Sil'),
                              style: TextStyle(color: _danger),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              if (missing.isNotEmpty) ...[
                const SizedBox(height: 16),
                _SectionHeader(
                  title: _t(
                    'videos.missing_title',
                    'Videosu olmayan hareketler',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final name in missing)
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 18),
                        label: Text(name),
                        onPressed: () => _add(context, name: name),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

typedef _VideoDraft = ({String name, ImageSource source});

class _AddVideoSheet extends StatefulWidget {
  const _AddVideoSheet({this.initialName, required this.suggestions});

  final String? initialName;

  /// Exercise names in plans that have no video yet.
  final List<String> suggestions;

  @override
  State<_AddVideoSheet> createState() => _AddVideoSheetState();
}

class _AddVideoSheetState extends State<_AddVideoSheet> {
  late final _name = TextEditingController(text: widget.initialName);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _pick(ImageSource source) {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() {
        _error = _t('videos.name_required', 'Hareketin adını yaz.');
      });
      return;
    }
    Navigator.of(context).pop<_VideoDraft>((name: name, source: source));
  }

  @override
  Widget build(BuildContext context) {
    return _FormSheet(
      title: _t('videos.add', 'Video ekle'),
      subtitle: _t(
        'videos.add_subtitle',
        'Ad, üyelere atanan hareketin adıyla aynı olmalı.',
      ),
      submitLabel: _t('common.cancel', 'Vazgeç'),
      onSubmit: () => Navigator.of(context).pop(),
      children: [
        TextField(
          controller: _name,
          autofocus: widget.initialName == null,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 80,
          onChanged: (_) => setState(() => _error = null),
          decoration: InputDecoration(
            labelText: _t('videos.name', 'Hareket adı'),
            hintText: 'Örn. Bench press',
            errorText: _error,
            counterText: '',
          ),
        ),
        if (widget.suggestions.isNotEmpty) ...[
          _FieldLabel(
            _t('videos.suggestions', 'Planlarda olup videosu olmayanlar'),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in widget.suggestions.take(12))
                _PillChoice(
                  label: name,
                  selected: _name.text.trim() == name,
                  onTap: () => setState(() => _name.text = name),
                ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _pick(ImageSource.camera),
                icon: const Icon(Icons.videocam_rounded),
                label: Text(_t('videos.record', 'Video çek')),
                style: FilledButton.styleFrom(
                  backgroundColor: _ink,
                  foregroundColor: _onInk,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.video_library_outlined),
                label: Text(_t('videos.gallery', 'Galeriden')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _ink,
                  side: BorderSide(color: _line),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Compresses the picked video, uploads it and shows the progress; pops true
/// on success.
class _VideoUploadDialog extends StatefulWidget {
  const _VideoUploadDialog({
    required this.name,
    required this.path,
    required this.upload,
  });

  final String name;
  final String path;
  final Future<void> Function(File file, void Function(double) onProgress)
  upload;

  @override
  State<_VideoUploadDialog> createState() => _VideoUploadDialogState();
}

class _VideoUploadDialogState extends State<_VideoUploadDialog> {
  String _step = '';
  double? _progress;
  String? _error;
  Subscription? _compressProgress;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _compressProgress?.unsubscribe();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() {
      _step = _t('videos.compressing', 'Video küçültülüyor…');
      _progress = null;
      _error = null;
    });
    try {
      _compressProgress = VideoCompress.compressProgress$.subscribe((percent) {
        if (mounted) setState(() => _progress = percent / 100);
      });
      // Phone videos are huge; 960x540 keeps a minute near 20 MB.
      final info = await VideoCompress.compressVideo(
        widget.path,
        quality: VideoQuality.Res960x540Quality,
        includeAudio: true,
      );
      _compressProgress?.unsubscribe();
      _compressProgress = null;
      final file = info?.file;
      if (file == null) throw const FormatException('compress');
      if ((info?.duration ?? 0) > _maxVideoLength.inMilliseconds + 1000) {
        throw ApiException(
          'too_long',
          _t('videos.too_long', 'Video en fazla 3 dakika olabilir.'),
        );
      }
      if (!mounted) return;
      setState(() {
        _step = _t('videos.uploading', 'Yükleniyor…');
        _progress = 0;
      });
      await widget.upload(file, (progress) {
        if (mounted) setState(() => _progress = progress);
      });
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Object {
      if (mounted) {
        setState(() {
          _error = _t('videos.prepare_failed', 'Video hazırlanamadı.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error case final error?)
            Text(error, style: TextStyle(color: _danger))
          else ...[
            Text(_step),
            const SizedBox(height: 14),
            LinearProgressIndicator(value: _progress),
            if (_progress case final progress?) ...[
              const SizedBox(height: 6),
              Text(
                '%${(progress * 100).round()}',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ],
        ],
      ),
      actions: [
        if (_error != null) ...[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_t('common.close', 'Kapat')),
          ),
          FilledButton(
            onPressed: _run,
            style: FilledButton.styleFrom(backgroundColor: _ink),
            child: Text(_t('common.retry', 'Tekrar dene')),
          ),
        ] else
          TextButton(
            onPressed: () {
              VideoCompress.cancelCompression();
              Navigator.of(context).pop(false);
            },
            child: Text(_t('common.cancel', 'Vazgeç')),
          ),
      ],
    );
  }
}
