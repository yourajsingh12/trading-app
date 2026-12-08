import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/formatting/formatters.dart';
import '../../../../shared/widgets/common.dart';
import '../../../../shared/widgets/price_flash.dart';
import '../../application/market_providers.dart';

/// The smallest live-price building block: LTP with flash + change line.
///
/// This is the *only* widget in a row that listens to ticks, so a price
/// update rebuilds just these two Text widgets, not the whole row.
class LivePriceCell extends ConsumerWidget {
  const LivePriceCell({
    super.key,
    required this.symbol,
    this.crossAxisAlignment = CrossAxisAlignment.end,
    this.ltpFontSize = 15,
    this.showChange = true,
  });

  final String symbol;
  final CrossAxisAlignment crossAxisAlignment;
  final double ltpFontSize;
  final bool showChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(quoteProvider(symbol));
    final colors = context.trade;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: crossAxisAlignment,
      children: [
        PriceFlash(
          sequence: q.sequence,
          direction: q.direction,
          child: Text(
            Fmt.money(q.ltp, symbol: false),
            style: TextStyle(
              fontSize: ltpFontSize,
              fontWeight: FontWeight.w600,
              color: colors.forSign(q.change.paise.sign),
              fontFeatures: tabularFigures,
            ),
          ),
        ),
        if (showChange) ...[
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: ChangeText(change: q.change, percent: q.changePercent),
          ),
        ],
      ],
    );
  }
}
