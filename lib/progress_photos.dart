part of 'trainer_app.dart';

const _poseLabels = {'front': 'Ön', 'side': 'Yan', 'back': 'Arka'};

/// Image bytes by photo id, kept while the app runs so lists and the viewer
/// do not download a photo twice.
final Map<String, Future<Uint8List>> _photoBytes = {};

/// Progress photos with a first-vs-latest comparison for each pose. Read-only
/// for the member; the trainer adds and deletes.
class _ProgressPhotos extends StatefulWidget {
  const _ProgressPhotos({
    super.key,
    required this.load,
    required this.image,
    this.upload,
    this.delete,
  });

  /// Oldest first.
  final Future<List<ApiPhoto>> Function() load;
  final Future<Uint8List> Function(String id) image;

  /// Null hides adding (the member's view).
  final Future<void> Function(_PhotoDraft draft)? upload;
  final Future<void> Function(ApiPhoto photo)? delete;

  @override
  State<_ProgressPhotos> createState() => _ProgressPhotosState();
}

class _ProgressPhotosState extends State<_ProgressPhotos> {
  late Future<List<ApiPhoto>> _photos = widget.load();
  bool _uploading = false;

  void _reload() => setState(() => _photos = widget.load());

  Future<void> _add() async {
    final upload = widget.upload;
    if (upload == null) return;
    final draft = await _showFormSheet<_PhotoDraft>(
      context,
      const _PhotoSheet(),
    );
    if (draft == null || !mounted) return;
    setState(() => _uploading = true);
    final done = await _guard(context, () async {
      await upload(draft);
      return true;
    });
    if (!mounted) return;
    setState(() => _uploading = false);
    if (done == true) {
      _reload();
      _showSnack(context, 'Fotoğraf eklendi.');
    }
  }

  Future<void> _open(List<ApiPhoto> photos, ApiPhoto photo) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => _PhotoViewer(
          photos: photos,
          initial: photo,
          image: widget.image,
          delete: widget.delete,
        ),
      ),
    );
    if (deleted == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ApiPhoto>>(
      future: _photos,
      builder: (context, snapshot) {
        final photos = snapshot.data ?? const <ApiPhoto>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionHeader(
              title: 'Gelişim fotoğrafları',
              actionLabel: widget.upload == null || _uploading
                  ? null
                  : '+ Fotoğraf',
              onAction: _add,
            ),
            const SizedBox(height: 10),
            if (_uploading)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: LinearProgressIndicator(),
              ),
            if (snapshot.connectionState != ConnectionState.done)
              const SizedBox(
                height: 80,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (snapshot.hasError)
              _DetailInfoCard(
                icon: Icons.cloud_off_rounded,
                title: 'Fotoğraflar yüklenemedi',
                detail: 'Aşağı çekip yenilemeyi dene.',
              )
            else if (photos.isEmpty)
              _DetailInfoCard(
                icon: Icons.photo_camera_outlined,
                title: 'Henüz fotoğraf yok',
                detail: widget.upload == null
                    ? 'Antrenörün gelişim fotoğrafı ekledikçe burada görünecek.'
                    : 'İlk hali kaydet; sonraki fotoğraflarla yan yana '
                          'karşılaştırılır.',
              )
            else ...[
              for (final pose in _poseLabels.keys)
                if (photos.where((photo) => photo.pose == pose).toList()
                    case final ofPose when ofPose.isNotEmpty)
                  _PoseComparison(
                    label: _poseLabels[pose]!,
                    first: ofPose.first,
                    latest: ofPose.length > 1 ? ofPose.last : null,
                    image: widget.image,
                    onOpen: (photo) => _open(photos, photo),
                  ),
              const SizedBox(height: 4),
              Text(
                'Tüm fotoğraflar (${photos.length})',
                style: TextStyle(
                  color: _muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                // 70 px wide 3:4 tiles plus the date line.
                height: 122,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: photos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final photo = photos[photos.length - 1 - index];
                    return SizedBox(
                      width: 70,
                      child: _PhotoTile(
                        photo: photo,
                        image: widget.image,
                        onTap: () => _open(photos, photo),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// The first and the latest photo of one pose, side by side.
class _PoseComparison extends StatelessWidget {
  const _PoseComparison({
    required this.label,
    required this.first,
    required this.latest,
    required this.image,
    required this.onOpen,
  });

  final String label;
  final ApiPhoto first;
  final ApiPhoto? latest;
  final Future<Uint8List> Function(String id) image;
  final ValueChanged<ApiPhoto> onOpen;

  @override
  Widget build(BuildContext context) {
    final latest = this.latest;
    final days = latest?.takenOn.difference(first.takenOn).inDays;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  color: _ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              if (days != null && days > 0)
                Text(
                  '$days gün arayla',
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _PhotoTile(
                  photo: first,
                  image: image,
                  caption: latest == null ? null : 'İlk',
                  onTap: () => onOpen(first),
                ),
              ),
              if (latest != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _PhotoTile(
                    photo: latest,
                    image: image,
                    caption: 'Son',
                    onTap: () => onOpen(latest),
                  ),
                ),
              ] else
                const Expanded(child: SizedBox()),
            ],
          ),
        ],
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.photo,
    required this.image,
    required this.onTap,
    this.caption,
  });

  final ApiPhoto photo;
  final Future<Uint8List> Function(String id) image;
  final VoidCallback onTap;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 3 / 4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Material(
              color: _canvas,
              child: InkWell(
                onTap: onTap,
                child: _PhotoImage(
                  photo: photo,
                  image: image,
                  fit: BoxFit.cover,
                  cacheWidth: 400,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          [?caption, _shortDate(photo.takenOn)].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: _muted, fontSize: 11),
        ),
      ],
    );
  }
}

class _PhotoImage extends StatelessWidget {
  const _PhotoImage({
    required this.photo,
    required this.image,
    required this.fit,
    this.cacheWidth,
  });

  final ApiPhoto photo;
  final Future<Uint8List> Function(String id) image;
  final BoxFit fit;

  /// Decodes at this width to save memory in lists.
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _photoBytes.putIfAbsent(photo.id, () => image(photo.id)),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          // Let a later visit try again.
          _photoBytes.remove(photo.id);
          return Center(
            child: Icon(Icons.broken_image_outlined, color: _muted),
          );
        }
        final bytes = snapshot.data;
        if (bytes == null) {
          return const Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        return Image.memory(
          bytes,
          fit: fit,
          cacheWidth: cacheWidth,
          gaplessPlayback: true,
          semanticLabel:
              '${_poseLabels[photo.pose]} · ${_shortDate(photo.takenOn)}',
        );
      },
    );
  }
}

/// Full screen, swiping between all photos; the trainer may delete.
class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({
    required this.photos,
    required this.initial,
    required this.image,
    this.delete,
  });

  final List<ApiPhoto> photos;
  final ApiPhoto initial;
  final Future<Uint8List> Function(String id) image;
  final Future<void> Function(ApiPhoto photo)? delete;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late int _index = widget.photos.indexOf(widget.initial);
  late final _controller = PageController(initialPage: _index);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final delete = widget.delete;
    if (delete == null) return;
    final photo = widget.photos[_index];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Fotoğraf silinsin mi?'),
        content: const Text('Bu fotoğraf kalıcı olarak silinir.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: _danger),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final done = await _guard(context, () async {
      await delete(photo);
      return true;
    });
    if (done == true && mounted) {
      _photoBytes.remove(photo.id);
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photos[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          '${_poseLabels[photo.pose]} · ${_longDate(photo.takenOn)}',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          if (widget.delete != null)
            IconButton(
              onPressed: _delete,
              tooltip: 'Fotoğrafı sil',
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.photos.length,
        onPageChanged: (index) => setState(() => _index = index),
        itemBuilder: (context, index) => InteractiveViewer(
          maxScale: 4,
          child: Center(
            child: _PhotoImage(
              photo: widget.photos[index],
              image: widget.image,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}

/// A photo picked for upload.
typedef _PhotoDraft = ({Uint8List jpeg, DateTime takenOn, String pose});

class _PhotoSheet extends StatefulWidget {
  const _PhotoSheet();

  @override
  State<_PhotoSheet> createState() => _PhotoSheetState();
}

class _PhotoSheetState extends State<_PhotoSheet> {
  String _pose = 'front';
  DateTime _day = _dateOnly(DateTime.now());
  bool _picking = false;

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2015),
      lastDate: _dateOnly(DateTime.now()),
    );
    if (picked != null) setState(() => _day = picked);
  }

  Future<void> _pick(ImageSource source) async {
    setState(() => _picking = true);
    try {
      // Re-encoded as a JPEG of at most 1600 px, about 0.3-1 MB.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
        preferredCameraDevice: CameraDevice.rear,
      );
      if (file == null || !mounted) return;
      final jpeg = await file.readAsBytes();
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop<_PhotoDraft>((jpeg: jpeg, takenOn: _day, pose: _pose));
    } on Exception {
      if (mounted) {
        _showSnack(
          context,
          'Fotoğrafa erişilemedi. Ayarlar → Form Studio\'dan izin ver.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _FormSheet(
      title: 'Gelişim fotoğrafı',
      subtitle: 'Yalnızca sen ve üye görür. Üyenin onayıyla çek.',
      submitLabel: 'Vazgeç',
      onSubmit: () => Navigator.of(context).pop(),
      children: [
        const _FieldLabel('Açı'),
        Wrap(
          spacing: 8,
          children: [
            for (final MapEntry(key: pose, value: label) in _poseLabels.entries)
              _PillChoice(
                label: label,
                selected: _pose == pose,
                onTap: () => setState(() => _pose = pose),
              ),
          ],
        ),
        const _FieldLabel('Tarih'),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _pickDay,
            icon: const Icon(Icons.event_rounded),
            label: Text(_longDate(_day)),
            style: OutlinedButton.styleFrom(
              foregroundColor: _ink,
              side: BorderSide(color: _line),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _picking ? null : () => _pick(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_rounded),
                label: const Text('Fotoğraf çek'),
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
                onPressed: _picking ? null : () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Galeriden'),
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
