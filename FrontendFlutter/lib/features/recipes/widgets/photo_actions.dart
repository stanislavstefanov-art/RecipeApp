import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exceptions.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/sync/outbox/outbox_command.dart';
import '../../../core/sync/sync_providers.dart';
import '../data/recipe_images.dart';
import '../providers/recipe_edit_providers.dart';
import '../providers/recipes_providers.dart';

/// Add, change or remove the recipe photo. Online only: unlike text edits a photo is large and has no offline value,
/// so these act on the server first and the phone follows. A recipe that exists only on the phone (created offline,
/// not synced yet) has nothing to attach a photo to on the server, so it asks to sync first.
class PhotoActions extends ConsumerStatefulWidget {
  const PhotoActions({super.key, required this.recipeId, required this.hasImage});

  final String recipeId;
  final bool hasImage;

  @override
  ConsumerState<PhotoActions> createState() => _PhotoActionsState();
}

class _PhotoActionsState extends ConsumerState<PhotoActions> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, {required Future<bool> Function() allowed}) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!await allowed()) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.imageSyncFirst)));
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await action();
    } on NetworkException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.imageNeedsConnection)));
    } on ServerUnavailableException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.imageNeedsConnection)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(l10n, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _existsOnServer() async {
    final queued = await ref.read(outboxRepositoryProvider).all();
    return !queued.any((c) => c.type == OutboxType.createRecipe && c.recipeId == widget.recipeId);
  }

  Future<ImageOrigin?> _chooseOrigin() {
    final l10n = AppLocalizations.of(context);
    return showModalBottomSheet<ImageOrigin>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            key: const Key('photo-camera'),
            leading: const Icon(Icons.photo_camera),
            title: Text(l10n.imageCamera),
            onTap: () => Navigator.pop(context, ImageOrigin.camera),
          ),
          ListTile(
            key: const Key('photo-gallery'),
            leading: const Icon(Icons.photo_library),
            title: Text(l10n.imageGallery),
            onTap: () => Navigator.pop(context, ImageOrigin.gallery),
          ),
        ]),
      ),
    );
  }

  Future<void> _change() async {
    final origin = await _chooseOrigin();
    if (origin == null || !mounted) return;
    // Everything the upload needs is read before the first await.
    final picker = ref.read(imagePickerProvider);
    final service = ref.read(recipeImageServiceProvider);
    final repository = ref.read(recipesRepositoryProvider);
    final id = widget.recipeId;
    await _run(() async {
      final picked = await picker.pick(origin);
      if (picked == null) return;
      final url = await service.upload(id, picked);
      await repository.setImageUrl(id, url);
    }, allowed: _existsOnServer);
  }

  Future<void> _remove() async {
    final service = ref.read(recipeImageServiceProvider);
    final repository = ref.read(recipesRepositoryProvider);
    final id = widget.recipeId;
    await _run(() async {
      await service.remove(id);
      await repository.setImageUrl(id, null);
    }, allowed: _existsOnServer);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(spacing: 8, children: [
      OutlinedButton.icon(
        key: const Key('photo-change'),
        onPressed: _busy ? null : _change,
        icon: _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.add_a_photo_outlined),
        label: Text(widget.hasImage ? l10n.imageChange : l10n.imageAdd),
      ),
      if (widget.hasImage)
        TextButton(
          key: const Key('photo-remove'),
          onPressed: _busy ? null : _remove,
          child: Text(l10n.imageRemove),
        ),
    ]);
  }
}
