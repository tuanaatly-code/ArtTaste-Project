import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../application/interaction_providers.dart';
import '../domain/user_interaction.dart';

class InteractionControls extends ConsumerStatefulWidget {
  const InteractionControls({
    required this.uid,
    required this.artworkId,
    this.onDisliked,
    this.onChanged,
    this.showDislike = true,
    super.key,
  });

  final String uid;
  final String artworkId;
  final VoidCallback? onDisliked;
  final VoidCallback? onChanged;
  final bool showDislike;

  @override
  ConsumerState<InteractionControls> createState() =>
      _InteractionControlsState();
}

class _InteractionControlsState extends ConsumerState<InteractionControls> {
  bool _busy = false;

  Future<void> _setReaction(InteractionReaction reaction) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(interactionRepositoryProvider)
          .setReaction(
            uid: widget.uid,
            artworkId: widget.artworkId,
            reaction: reaction,
          );
      widget.onChanged?.call();
      if (reaction == InteractionReaction.dislike) {
        widget.onDisliked?.call();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save your reaction.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleSaved(bool currentlySaved) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(interactionRepositoryProvider)
          .setSaved(
            uid: widget.uid,
            artworkId: widget.artworkId,
            saved: !currentlySaved,
          );
      widget.onChanged?.call();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update your saved works.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final interaction = ref.watch(
      userInteractionProvider((
        uid: widget.uid,
        artworkId: widget.artworkId,
      )),
    );
    final current = interaction.value;
    final isLike = current?.reaction == InteractionReaction.like;
    final isDislike = current?.reaction == InteractionReaction.dislike;
    final isSaved = current?.saved ?? false;
    final disabled = _busy || interaction.isLoading;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ControlButton(
          key: ValueKey('like-${widget.artworkId}'),
          tooltip: 'Like',
          icon: isLike ? Icons.favorite : Icons.favorite_border,
          selected: isLike,
          disabled: disabled,
          onPressed: () => _setReaction(InteractionReaction.like),
        ),
        if (widget.showDislike)
          _ControlButton(
            key: ValueKey('dislike-${widget.artworkId}'),
            tooltip: 'Dislike',
            icon: isDislike
                ? Icons.thumb_down
                : Icons.thumb_down_outlined,
            selected: isDislike,
            disabled: disabled,
            onPressed: () => _setReaction(InteractionReaction.dislike),
          ),
        _ControlButton(
          key: ValueKey('save-${widget.artworkId}'),
          tooltip: isSaved ? 'Unsave' : 'Save',
          icon: isSaved ? Icons.bookmark : Icons.bookmark_border,
          selected: isSaved,
          disabled: disabled,
          onPressed: () => _toggleSaved(isSaved),
        ),
      ],
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.tooltip,
    required this.icon,
    required this.selected,
    required this.disabled,
    required this.onPressed,
    super.key,
  });

  final String tooltip;
  final IconData icon;
  final bool selected;
  final bool disabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: disabled ? null : onPressed,
      icon: Icon(icon),
      color: selected ? ArtTasteColors.accent : ArtTasteColors.muted,
      visualDensity: VisualDensity.compact,
    );
  }
}
