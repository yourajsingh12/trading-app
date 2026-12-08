import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../shared/widgets/common.dart';
import '../application/watchlist_controller.dart';
import '../domain/watchlist.dart';

Future<void> promptCreateWatchlist(BuildContext context, WidgetRef ref) async {
  final controller = ref.read(watchlistControllerProvider.notifier);
  final created = await showDialog<Watchlist>(
    context: context,
    builder: (_) => _NameDialog(
      title: 'New watchlist',
      confirmLabel: 'Create',
      initial: 'Watchlist ${ref.read(watchlistControllerProvider).lists.length + 1}',
      onSubmit: controller.create,
    ),
  );
  if (created != null && context.mounted) showAppSnack(context, '"${created.name}" created');
}

Future<void> promptRenameWatchlist(BuildContext context, WidgetRef ref, Watchlist list) async {
  final controller = ref.read(watchlistControllerProvider.notifier);
  await showDialog<void>(
    context: context,
    builder: (_) => _NameDialog(
      title: 'Rename watchlist',
      confirmLabel: 'Save',
      initial: list.name,
      onSubmit: (name) => controller.rename(list.id, name),
    ),
  );
}

Future<void> confirmDeleteWatchlist(BuildContext context, WidgetRef ref, Watchlist list) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete watchlist?'),
      content: Text('"${list.name}" and its ${list.symbols.length} stock(s) will be removed. This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok == true) {
    ref.read(watchlistControllerProvider.notifier).delete(list.id);
    if (context.mounted) showAppSnack(context, '"${list.name}" deleted');
  }
}

Future<void> showWatchlistActions(BuildContext context, WidgetRef ref, Watchlist list) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(list.name, style: Theme.of(ctx).textTheme.titleMedium),
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Rename'),
            onTap: () {
              Navigator.pop(ctx);
              promptRenameWatchlist(context, ref, list);
            },
          ),
          ListTile(
            leading: Icon(Icons.delete_outline, color: Theme.of(ctx).colorScheme.error),
            title: Text('Delete', style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
            onTap: () {
              Navigator.pop(ctx);
              confirmDeleteWatchlist(context, ref, list);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Name entry dialog that shows controller validation errors inline.
class _NameDialog<T> extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.confirmLabel,
    required this.initial,
    required this.onSubmit,
  });

  final String title;
  final String confirmLabel;
  final String initial;
  final T Function(String name) onSubmit;

  @override
  State<_NameDialog<T>> createState() => _NameDialogState<T>();
}

class _NameDialogState<T> extends State<_NameDialog<T>> {
  late final TextEditingController _text = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      final result = widget.onSubmit(_text.text);
      Navigator.pop(context, result);
    } on WatchlistException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _text,
        autofocus: true,
        maxLength: AppConfig.maxWatchlistNameLength,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(hintText: 'Watchlist name', errorText: _error),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(88, 40)),
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
