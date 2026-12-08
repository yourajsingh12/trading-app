import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../shared/widgets/common.dart';
import '../../market/domain/stock.dart';
import '../../market/presentation/widgets/feed_status_bar.dart';
import '../../market/presentation/widgets/live_price.dart';
import '../application/watchlist_controller.dart';
import '../domain/watchlist.dart';
import 'watchlist_dialogs.dart';
import 'stock_picker_sheet.dart';

/// Feature 1 — multiple user-managed watchlists with live prices.
class WatchlistScreen extends ConsumerWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(watchlistControllerProvider);
    final active = state.active;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Watchlist'),
        actions: [
          if (active != null)
            IconButton(
              tooltip: 'Add stocks',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => showStockPicker(context, watchlistId: active.id),
            ),
          if (active != null)
            PopupMenuButton<_Menu>(
              tooltip: 'Watchlist options',
              onSelected: (m) => switch (m) {
                _Menu.create => promptCreateWatchlist(context, ref),
                _Menu.rename => promptRenameWatchlist(context, ref, active),
                _Menu.delete => confirmDeleteWatchlist(context, ref, active),
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: _Menu.create, child: ListTile(leading: Icon(Icons.playlist_add), title: Text('New watchlist'))),
                PopupMenuItem(value: _Menu.rename, child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Rename'))),
                PopupMenuItem(value: _Menu.delete, child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Delete'))),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          const FeedStatusBar(),
          if (state.lists.isNotEmpty) _WatchlistTabs(state: state),
          const Divider(),
          Expanded(
            child: active == null
                ? EmptyState(
                    icon: Icons.bookmarks_outlined,
                    title: 'No watchlists yet',
                    message: 'Create a watchlist to track the stocks you care about.',
                    action: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(200, 46)),
                      onPressed: () => promptCreateWatchlist(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text('Create watchlist'),
                    ),
                  )
                : _WatchlistBody(watchlist: active),
          ),
        ],
      ),
    );
  }
}

enum _Menu { create, rename, delete }

class _WatchlistTabs extends ConsumerWidget {
  const _WatchlistTabs({required this.state});
  final WatchlistsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.trade;
    final activeId = state.active?.id;
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (final w in state.lists)
            _Tab(
              key: ValueKey(w.id),
              label: w.name,
              count: w.symbols.length,
              selected: w.id == activeId,
              onTap: () => ref.read(watchlistControllerProvider.notifier).select(w.id),
              onLongPress: () => showWatchlistActions(context, ref, w),
            ),
          if (state.lists.length < AppConfig.maxWatchlists)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: ActionChip(
                avatar: Icon(Icons.add, size: 16, color: Theme.of(context).colorScheme.primary),
                label: const Text('New'),
                labelStyle: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.primary),
                visualDensity: VisualDensity.compact,
                side: BorderSide(color: colors.divider),
                onPressed: () => promptCreateWatchlist(context, ref),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = context.trade.muted;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: selected ? primary : Colors.transparent, width: 2.5)),
        ),
        alignment: Alignment.center,
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: label),
            TextSpan(text: '  $count', style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w500)),
          ]),
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? primary : muted,
          ),
        ),
      ),
    );
  }
}

class _WatchlistBody extends ConsumerWidget {
  const _WatchlistBody({required this.watchlist});
  final Watchlist watchlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (watchlist.symbols.isEmpty) {
      return EmptyState(
        icon: Icons.playlist_add,
        title: '"${watchlist.name}" is empty',
        message: 'Add stocks to see their live prices here.',
        action: OutlinedButton.icon(
          onPressed: () => showStockPicker(context, watchlistId: watchlist.id),
          icon: const Icon(Icons.add),
          label: const Text('Add stocks'),
        ),
      );
    }

    final controller = ref.read(watchlistControllerProvider.notifier);
    return ReorderableListView.builder(
      // A distinct PageStorageKey per list keeps scroll positions separate.
      key: PageStorageKey('watchlist-${watchlist.id}'),
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: watchlist.symbols.length,
      onReorder: (from, to) => controller.reorder(watchlist.id, from, to),
      proxyDecorator: (child, _, animation) => Material(
        elevation: 6,
        color: Theme.of(context).colorScheme.surface,
        shadowColor: Colors.black26,
        child: child,
      ),
      itemBuilder: (context, index) {
        final symbol = watchlist.symbols[index];
        // The key is the *symbol* (scoped to the list), never the index —
        // so after a reorder each row keeps its own element/state and its
        // live-price subscription stays bound to the correct stock.
        return _DismissibleRow(
          key: ValueKey('${watchlist.id}/$symbol'),
          watchlistId: watchlist.id,
          symbol: symbol,
          index: index,
        );
      },
    );
  }
}

class _DismissibleRow extends ConsumerWidget {
  const _DismissibleRow({
    super.key,
    required this.watchlistId,
    required this.symbol,
    required this.index,
  });

  final String watchlistId;
  final String symbol;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.trade;
    return Dismissible(
      key: ValueKey('dismiss/$watchlistId/$symbol'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: colors.loss,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline, color: Colors.white),
            SizedBox(width: 6),
            Text('Remove', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
      onDismissed: (_) {
        final controller = ref.read(watchlistControllerProvider.notifier);
        controller.removeSymbol(watchlistId, symbol);
        final messenger = ScaffoldMessenger.of(context);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text('$symbol removed'),
            action: SnackBarAction(
              label: 'UNDO',
              onPressed: () => controller.insertSymbol(watchlistId, symbol, index),
            ),
          ));
      },
      child: WatchlistRow(symbol: symbol, index: index),
    );
  }
}

class WatchlistRow extends StatelessWidget {
  const WatchlistRow({super.key, required this.symbol, required this.index});
  final String symbol;
  final int index;

  @override
  Widget build(BuildContext context) {
    final stock = Instruments.bySymbol(symbol);
    final colors = context.trade;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push(AppRoutes.ticket(symbol)),
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(symbol, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(
                      'NSE · ${stock.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: colors.muted),
                    ),
                  ],
                ),
              ),
              LivePriceCell(symbol: symbol),
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Icon(Icons.drag_indicator, color: colors.muted, size: 22),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
