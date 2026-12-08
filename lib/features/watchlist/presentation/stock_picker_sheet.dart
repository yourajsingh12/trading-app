import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../market/domain/stock.dart';
import '../../market/presentation/widgets/live_price.dart';
import '../application/watchlist_controller.dart';

/// Bottom sheet listing the 10 available stocks. Tapping toggles membership
/// in the given watchlist immediately.
Future<void> showStockPicker(BuildContext context, {required String watchlistId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.85,
      child: _StockPicker(watchlistId: watchlistId),
    ),
  );
}

class _StockPicker extends ConsumerStatefulWidget {
  const _StockPicker({required this.watchlistId});
  final String watchlistId;

  @override
  ConsumerState<_StockPicker> createState() => _StockPickerState();
}

class _StockPickerState extends ConsumerState<_StockPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(watchlistControllerProvider.select((s) => s.byId(widget.watchlistId)));
    final colors = context.trade;
    if (list == null) {
      return const Center(child: Text('This watchlist no longer exists.'));
    }

    final q = _query.trim().toUpperCase();
    final stocks = Instruments.all
        .where((s) => q.isEmpty || s.symbol.contains(q) || s.name.toUpperCase().contains(q))
        .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text('Add to "${list.name}"',
                    style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              ),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search e.g. infy, bank',
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: stocks.isEmpty
              ? Center(child: Text('No stocks match "$_query"', style: TextStyle(color: colors.muted)))
              : ListView.separated(
                  itemCount: stocks.length,
                  separatorBuilder: (_, _) => const Divider(indent: 16, endIndent: 16),
                  itemBuilder: (context, i) {
                    final stock = stocks[i];
                    final added = list.contains(stock.symbol);
                    final controller = ref.read(watchlistControllerProvider.notifier);
                    return ListTile(
                      key: ValueKey(stock.symbol),
                      onTap: () => added
                          ? controller.removeSymbol(list.id, stock.symbol)
                          : controller.addSymbol(list.id, stock.symbol),
                      title: Text(stock.symbol, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(stock.name, style: TextStyle(fontSize: 12, color: colors.muted)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          LivePriceCell(symbol: stock.symbol, ltpFontSize: 13.5, showChange: false),
                          const SizedBox(width: 8),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 150),
                            child: Icon(
                              added ? Icons.check_circle : Icons.add_circle_outline,
                              key: ValueKey(added),
                              color: added ? Theme.of(context).colorScheme.primary : colors.muted,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
