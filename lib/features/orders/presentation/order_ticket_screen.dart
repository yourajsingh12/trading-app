import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../core/formatting/formatters.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/price_flash.dart';
import '../../market/application/market_providers.dart';
import '../../market/domain/stock.dart';
import '../../portfolio/application/portfolio_controller.dart';
import '../../portfolio/domain/order_rules.dart';
import '../../portfolio/domain/portfolio.dart';

/// Feature 3 — market order ticket.
///
/// The LTP, order value and validation all re-evaluate live as ticks arrive.
/// The actual execution price is snapshotted by the controller at the moment
/// of submission, not taken from what's currently painted.
class OrderTicketScreen extends ConsumerStatefulWidget {
  const OrderTicketScreen({super.key, required this.symbol, this.initialSide = OrderSide.buy});

  final String symbol;
  final OrderSide initialSide;

  @override
  ConsumerState<OrderTicketScreen> createState() => _OrderTicketScreenState();
}

class _OrderTicketScreenState extends ConsumerState<OrderTicketScreen> {
  late OrderSide _side = widget.initialSide;
  final _qty = TextEditingController();
  final _focus = FocusNode();
  bool _attempted = false; // show "enter a quantity" only after a submit try
  bool _submitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _qty.addListener(() => setState(() => _submitError = null));
  }

  @override
  void dispose() {
    _qty.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _attempted = true;
      _submitting = true;
    });
    HapticFeedback.mediumImpact();
    final result = await ref.read(portfolioControllerProvider.notifier).placeMarketOrder(
          symbol: widget.symbol,
          side: _side,
          rawQuantity: _qty.text,
        );
    if (!mounted) return;
    switch (result) {
      case OrderPlaced(:final order):
        context.pushReplacement(AppRoutes.orderConfirmation(order.id));
      case OrderRejected(:final error):
        setState(() {
          _submitting = false;
          _submitError = error.message;
        });
    }
  }

  void _setQty(int q) {
    final text = q.clamp(0, AppConfig.maxOrderQuantity).toString();
    _qty.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }

  void _step(int delta) {
    final current = OrderRules.parseQuantity(_qty.text).quantity ?? 0;
    _setQty((current + delta).clamp(1, AppConfig.maxOrderQuantity));
  }

  @override
  Widget build(BuildContext context) {
    if (!Instruments.isKnown(widget.symbol)) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.error_outline,
          title: 'Unknown stock',
          message: '"${widget.symbol}" is not a tradable instrument.',
        ),
      );
    }

    final colors = context.trade;
    final stock = Instruments.bySymbol(widget.symbol);
    final quote = ref.watch(quoteProvider(widget.symbol));
    final portfolio = ref.watch(portfolioControllerProvider);
    final live = ref.watch(feedSettingsProvider.select((s) => s.isLive));
    final sideColor = _side == OrderSide.buy ? colors.buy : colors.sell;

    // Live validation against the *current* LTP.
    final parsed = OrderRules.parseQuantity(_qty.text);
    final qty = parsed.quantity;
    OrderError? error = parsed.error;
    if (error is EmptyQuantity && !_attempted) error = null;
    if (qty != null) {
      error = OrderRules.validate(
        side: _side,
        quantity: qty,
        price: quote.ltp,
        portfolio: portfolio,
        symbol: widget.symbol,
      );
    }
    final orderValue = qty == null ? null : quote.ltp.times(qty);
    final held = portfolio.heldQuantity(widget.symbol);
    final maxAffordable = quote.ltp.isZero ? 0 : portfolio.balance.paise ~/ quote.ltp.paise;
    final canSubmit = live && qty != null && error == null && !_submitting;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: sideColor,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${_side.label} ${stock.symbol}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white)),
            const SizedBox(height: 2),
            Row(
              children: [
                const Text('NSE  ', style: TextStyle(fontSize: 12, color: Colors.white70)),
                PriceFlash(
                  sequence: quote.sequence,
                  direction: quote.direction,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    Fmt.money(quote.ltp),
                    style: const TextStyle(fontSize: 12.5, color: Colors.white, fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
                  ),
                ),
                Flexible(
                  child: Text(
                    '  ${Fmt.signedMoney(quote.change)} (${Fmt.percent(quote.changePercent)})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.white70, fontFeatures: tabularFigures),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                children: [
                  _SideToggle(
                    side: _side,
                    onChanged: (s) => setState(() {
                      _side = s;
                      _submitError = null;
                    }),
                  ),
                  if (!live) ...[const SizedBox(height: 14), const _Banner(text: 'Market feed is paused. Resume it to trade.')],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Text('Quantity', style: TextStyle(fontSize: 13, color: colors.muted, fontWeight: FontWeight.w500)),
                      const Spacer(),
                      if (_side == OrderSide.sell)
                        _QuickChip(label: 'Max ${Fmt.quantity(held)}', onTap: held > 0 ? () => _setQty(held) : null)
                      else
                        _QuickChip(
                          label: 'Max ${Fmt.quantity(maxAffordable.clamp(0, AppConfig.maxOrderQuantity))}',
                          onTap: maxAffordable > 0 ? () => _setQty(maxAffordable) : null,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('qty-field'),
                    controller: _qty,
                    focusNode: _focus,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
                    // Allow '-' and '.' so mistakes can be explained inline,
                    // rather than silently swallowed.
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]')),
                      LengthLimitingTextInputFormatter(10),
                    ],
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
                    decoration: InputDecoration(
                      hintText: '0',
                      errorText: error?.message,
                      errorMaxLines: 3,
                      prefixIcon: IconButton(icon: const Icon(Icons.remove), onPressed: () => _step(-1)),
                      suffixIcon: IconButton(icon: const Icon(Icons.add), onPressed: () => _step(1)),
                    ),
                    textAlign: TextAlign.center,
                    onSubmitted: (_) => canSubmit ? _submit() : setState(() => _attempted = true),
                  ),
                  const SizedBox(height: 18),
                  _InfoCard(
                    rows: [
                      _InfoRow('Order type', 'Market', trailing: Text('at LTP', style: TextStyle(fontSize: 12, color: colors.muted))),
                      _InfoRow(
                        'Order value',
                        orderValue == null ? '—' : Fmt.money(orderValue),
                        emphasize: true,
                        hint: qty == null ? null : '${Fmt.quantity(qty)} × ${Fmt.money(quote.ltp)}',
                      ),
                      if (_side == OrderSide.buy) ...[
                        _InfoRow('Available funds', Fmt.money(portfolio.balance)),
                        _InfoRow(
                          'Funds after order',
                          orderValue == null ? '—' : Fmt.money(portfolio.balance - orderValue),
                          valueColor: orderValue != null && orderValue > portfolio.balance ? colors.loss : null,
                        ),
                      ] else ...[
                        _InfoRow('Shares held', Fmt.quantity(held)),
                        if (held > 0)
                          _InfoRow(
                            'Est. realised P&L',
                            qty == null || qty > held
                                ? '—'
                                : Fmt.signedMoney(quote.ltp.times(qty) - portfolio.holdings[widget.symbol]!.invested.scaled(qty, held), symbol: true),
                          ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Market orders execute at the last traded price at the moment you tap ${_side.label}. '
                    'The value shown updates live and may differ slightly from the final fill.',
                    style: TextStyle(fontSize: 11.5, color: colors.muted, height: 1.4),
                  ),
                ],
              ),
            ),
            if (_submitError != null) _Banner(text: _submitError!, margin: const EdgeInsets.fromLTRB(16, 0, 16, 10)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: FilledButton(
                key: const Key('submit-order'),
                style: FilledButton.styleFrom(backgroundColor: sideColor, disabledBackgroundColor: sideColor.withValues(alpha: 0.35)),
                onPressed: canSubmit ? _submit : null,
                child: _submitting
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    : Text(
                        orderValue == null ? _side.label : '${_side.label}  ·  ${Fmt.money(orderValue)}',
                        style: const TextStyle(color: Colors.white, fontFeatures: tabularFigures),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SideToggle extends StatelessWidget {
  const _SideToggle({required this.side, required this.onChanged});
  final OrderSide side;
  final ValueChanged<OrderSide> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.trade;
    Widget seg(OrderSide s, Color c) {
      final selected = s == side;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(s),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? c : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              s.label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: selected ? Colors.white : colors.muted,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: colors.surfaceAlt, borderRadius: BorderRadius.circular(10)),
      child: Row(children: [seg(OrderSide.buy, colors.buy), seg(OrderSide.sell, colors.sell)]),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 12, fontFeatures: tabularFigures)),
      visualDensity: VisualDensity.compact,
      onPressed: onTap,
    );
  }
}

class _InfoRow {
  const _InfoRow(this.label, this.value, {this.emphasize = false, this.valueColor, this.hint, this.trailing});
  final String label;
  final String value;
  final bool emphasize;
  final Color? valueColor;
  final String? hint;
  final Widget? trailing;
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.rows});
  final List<_InfoRow> rows;

  @override
  Widget build(BuildContext context) {
    final colors = context.trade;
    return Container(
      decoration: BoxDecoration(border: Border.all(color: colors.divider), borderRadius: BorderRadius.circular(10)),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rows[i].label,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: colors.muted)),
                        if (rows[i].hint != null)
                          Text(rows[i].hint!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: colors.muted, fontFeatures: tabularFigures)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (rows[i].trailing != null) ...[rows[i].trailing!, const SizedBox(width: 6)],
                  Text(
                    rows[i].value,
                    style: TextStyle(
                      fontSize: rows[i].emphasize ? 16 : 14,
                      fontWeight: rows[i].emphasize ? FontWeight.w700 : FontWeight.w500,
                      color: rows[i].valueColor,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, this.margin = EdgeInsets.zero});
  final String text;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final loss = context.trade.loss;
    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: loss.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: loss),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: loss))),
        ],
      ),
    );
  }
}
