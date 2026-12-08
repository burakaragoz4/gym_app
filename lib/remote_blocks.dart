part of 'trainer_app.dart';

/// Block ids the user closed, kept on the phone.
const _dismissedBlocksKey = 'dismissed_blocks';

/// Content blocks published for [slot]: announcements, tips, campaigns. Drawn
/// only with components the app ships, so a publish cannot add behaviour.
class _RemoteBlocks extends StatefulWidget {
  const _RemoteBlocks({
    required this.slot,
    required this.role,
    required this.onAction,
    this.spacing = 12,
  });

  /// `home_top` or `home_bottom`.
  final String slot;

  /// `trainer` or `member`.
  final String role;
  final ValueChanged<RemoteAction> onAction;

  /// Space after the blocks; none when there is nothing to show.
  final double spacing;

  @override
  State<_RemoteBlocks> createState() => _RemoteBlocksState();
}

class _RemoteBlocksState extends State<_RemoteBlocks> {
  Set<String> _dismissed = const {};

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      setState(() {
        _dismissed = (prefs.getStringList(_dismissedBlocksKey) ?? []).toSet();
      });
    });
  }

  Future<void> _dismiss(RemoteBlock block) async {
    setState(() => _dismissed = {..._dismissed, block.id});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_dismissedBlocksKey, _dismissed.toList());
  }

  @override
  Widget build(BuildContext context) {
    final blocks = [
      for (final block in _ui.blocksFor(
        widget.slot,
        widget.role,
        DateTime.now(),
      ))
        if (!_dismissed.contains(block.id)) block,
    ];
    if (blocks.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: widget.spacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, block) in blocks.indexed) ...[
            if (index > 0) const SizedBox(height: 12),
            _RemoteBlockView(
              block: block,
              onAction: widget.onAction,
              onDismiss: block.dismissible ? () => _dismiss(block) : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _RemoteBlockView extends StatelessWidget {
  const _RemoteBlockView({
    required this.block,
    required this.onAction,
    this.onDismiss,
  });

  final RemoteBlock block;
  final ValueChanged<RemoteAction> onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final items = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, item) in block.items.indexed) ...[
          if (index > 0) const SizedBox(height: 10),
          _RemoteItemView(item: item, onAction: onAction),
        ],
      ],
    );
    if (onDismiss == null) return items;
    return Stack(
      children: [
        items,
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            onPressed: onDismiss,
            tooltip: _t('blocks.dismiss', 'Kapat'),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close_rounded, size: 18, color: _muted),
          ),
        ),
      ],
    );
  }
}

class _RemoteItemView extends StatelessWidget {
  const _RemoteItemView({required this.item, required this.onAction});

  final RemoteItem item;
  final ValueChanged<RemoteAction> onAction;

  static const _icons = {
    'info': Icons.info_outline_rounded,
    'star': Icons.star_outline_rounded,
    'bolt': Icons.bolt_rounded,
    'event': Icons.event_available_rounded,
    'fitness': Icons.fitness_center_rounded,
    'food': Icons.restaurant_menu_rounded,
    'scale': Icons.monitor_weight_outlined,
    'campaign': Icons.campaign_outlined,
    'gift': Icons.card_giftcard_rounded,
    'heart': Icons.favorite_outline_rounded,
    'warning': Icons.warning_amber_rounded,
    'check': Icons.check_circle_outline_rounded,
    'photo': Icons.photo_camera_outlined,
    'chat': Icons.chat_bubble_outline_rounded,
  };

  ({Color background, Color foreground}) _tone(String tone) => switch (tone) {
    'accent' => (background: _lime, foreground: _onAccent),
    'success' => (background: _success.withAlpha(30), foreground: _ink),
    'warning' => (background: _warning.withAlpha(35), foreground: _ink),
    'danger' => (background: _danger.withAlpha(28), foreground: _ink),
    _ => (background: _surface, foreground: _ink),
  };

  @override
  Widget build(BuildContext context) {
    return switch (item) {
      RemoteText(:final text, :final style) => Text(
        text,
        style: switch (style) {
          'title' => TextStyle(
            color: _ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
          'caption' => TextStyle(color: _muted, fontSize: 12),
          _ => TextStyle(color: _ink, fontSize: 14, height: 1.4),
        },
      ),
      RemoteCard(
        :final title,
        :final body,
        :final icon,
        :final tone,
        :final action,
      ) =>
        _card(title, body, icon, _tone(tone), action),
      RemoteImage(:final url, :final aspect, :final alt, :final action) =>
        ClipRRect(
          borderRadius: _radius(18),
          child: Material(
            color: _surface,
            child: InkWell(
              onTap: action == null ? null : () => onAction(action),
              child: AspectRatio(
                aspectRatio: aspect,
                child: Image.network(
                  url.toString(),
                  fit: BoxFit.cover,
                  semanticLabel: alt.isEmpty ? null : alt,
                  // A broken link shows nothing rather than an error.
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      RemoteButton(:final label, :final action, :final primary) =>
        primary
            ? FilledButton(
                onPressed: () => onAction(action),
                style: FilledButton.styleFrom(
                  backgroundColor: _ink,
                  foregroundColor: _onInk,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: _radius(15)),
                ),
                child: Text(label),
              )
            : OutlinedButton(
                onPressed: () => onAction(action),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _ink,
                  side: BorderSide(color: _line),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: _radius(15)),
                ),
                child: Text(label),
              ),
      RemoteDivider() => Divider(color: _line, height: 1),
    };
  }

  Widget _card(
    String title,
    String body,
    String? icon,
    ({Color background, Color foreground}) tone,
    RemoteAction? action,
  ) {
    return Material(
      color: tone.background,
      borderRadius: _radius(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: action == null ? null : () => onAction(action),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 40, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_icons[icon] case final iconData?) ...[
                Icon(iconData, color: tone.foreground, size: 24),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: tone.foreground,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: TextStyle(
                          color: tone.foreground.withAlpha(210),
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (action != null)
                Icon(
                  Icons.chevron_right_rounded,
                  color: tone.foreground.withAlpha(160),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a published https link in the in-app browser.
Future<void> _openRemoteUrl(BuildContext context, Uri url) async {
  final opened = await launchUrl(url, mode: LaunchMode.inAppBrowserView);
  if (!opened && context.mounted) {
    _showSnack(context, _t('blocks.link_failed', 'Bağlantı açılamadı.'));
  }
}

/// The App Store page, used when the panel sets no other address.
final _defaultStoreUrl = Uri.parse(
  'https://apps.apple.com/tr/app/form-studio/id6842004290',
);

/// Covers the app while the panel asks for maintenance, or when this build
/// is older than the panel's minimum. [build] is this app's build number;
/// null skips the version check (tests, unknown platforms).
class RemoteAppGate extends StatelessWidget {
  const RemoteAppGate({
    super.key,
    required this.child,
    required this.appBuild,
    this.onRetry,
  });

  final Widget child;

  /// This app's build number; null skips the version check.
  final int? appBuild;

  /// Asks the server again (after maintenance ends).
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final app = _ui.app;
    final current = appBuild;
    final outdated =
        current != null && app.minBuild != null && current < app.minBuild!;
    final maintenance = app.maintenanceMessage;
    if (!outdated && maintenance == null) return child;

    return Stack(
      children: [
        child,
        Positioned.fill(
          child: Material(
            color: _canvas,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  children: [
                    const Spacer(flex: 2),
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: _ink,
                        borderRadius: _radius(22),
                      ),
                      child: Icon(
                        outdated
                            ? Icons.system_update_rounded
                            : Icons.construction_rounded,
                        color: _accentOnInk,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      outdated
                          ? _t('gate.update.title', 'Güncelleme gerekiyor')
                          : _t('gate.maintenance.title', 'Kısa bir bakımdayız'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      outdated
                          ? (app.updateMessage ??
                                _t(
                                  'gate.update.message',
                                  'Devam etmek için uygulamanın yeni sürümünü '
                                      'App Store\'dan yükle.',
                                ))
                          : maintenance!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _muted,
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                    const Spacer(flex: 3),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: outdated
                            ? () => launchUrl(
                                app.storeUrl == null
                                    ? _defaultStoreUrl
                                    : Uri.parse(app.storeUrl!),
                                mode: LaunchMode.externalApplication,
                              )
                            : onRetry,
                        style: FilledButton.styleFrom(
                          backgroundColor: _ink,
                          foregroundColor: _onInk,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: _radius(15),
                          ),
                        ),
                        child: Text(
                          outdated
                              ? _t('gate.update.button', 'App Store\'da aç')
                              : _t('gate.maintenance.button', 'Tekrar dene'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
