import 'package:flutter/material.dart';

Future<bool?> showAddPhotosConfirmation(
  BuildContext context, {
  required int photoCount,
}) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Add selected photos?'),
      content: Text(
        '$photoCount photo${photoCount == 1 ? '' : 's'} will be copied into Noor. '
        'Your original gallery photos will remain untouched.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Add photos'),
        ),
      ],
    ),
  );
}

Future<String?> showCreateFolderDialog(BuildContext context) async {
  final controller = TextEditingController();
  try {
    return await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create wallpaper folder'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Folder name',
            hintText: 'e.g. Makkah, Madinah, Nature',
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}

Future<String?> showMoveWallpaperDialog(
  BuildContext context, {
  required List<String> folders,
  required String currentFolder,
}) async {
  var target = folders.contains(currentFolder) ? currentFolder : 'Unsorted';
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Move wallpaper'),
        content: DropdownButtonFormField<String>(
          initialValue: target,
          decoration: const InputDecoration(labelText: 'Choose folder'),
          items: [
            for (final folder in folders)
              DropdownMenuItem(value: folder, child: Text(folder)),
          ],
          onChanged: (value) {
            if (value != null) setDialogState(() => target = value);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, target),
            child: const Text('Move'),
          ),
        ],
      ),
    ),
  );
}

Future<String?> showRenameFolderDialog(
  BuildContext context,
  String currentName,
) async {
  final controller = TextEditingController(text: currentName);
  try {
    return await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename folder'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'New folder name'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}

Future<bool?> confirmDeleteWallpaperFolder(
  BuildContext context,
  String folder,
) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Delete folder?'),
      content: Text(
        'Photos in "$folder" will be moved to Unsorted. Their files will not be deleted.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Keep folder'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Delete folder'),
        ),
      ],
    ),
  );
}

Future<bool?> confirmRemoveWallpaper(
  BuildContext context,
  String wallpaperName,
) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Remove wallpaper?'),
      content: Text(
        '“$wallpaperName” will be removed from Noor. '
        'The original photo in your phone Gallery will not be deleted.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Keep photo'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
}
