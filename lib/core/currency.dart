import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// Kyrgyzstani som currency sign (U+20C0). The app's display fonts (Work
/// Sans / Unbounded) don't include this glyph, so anywhere it's shown to
/// the user should go through [SomPrice] rather than plain [Text], which
/// renders it in a font that does (see [somFontFamily]).
const somSign = '⃀';

/// A font known to include the som sign glyph, for use as a
/// `fontFamilyFallback`/override wherever [somSign] is displayed outside of
/// [SomPrice] (e.g. an `InputDecoration.suffix`).
String? get somFontFamily => GoogleFonts.notoSans().fontFamily;

String _formatAmount(double price) =>
    NumberFormat('#,##0.##', 'ru').format(price);

/// Formats a price in Kyrgyzstani som as a plain string. Prefer [SomPrice]
/// wherever a widget context is available, since the currency sign may not
/// render correctly in the surrounding text's font otherwise.
String formatSom(double price) => '${_formatAmount(price)} $somSign';

/// Renders a price with the som sign, keeping the numeric part in
/// [style] but rendering the sign itself in a font that actually has that
/// glyph.
class SomPrice extends StatelessWidget {
  const SomPrice(
    this.price, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
  });

  final double price;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final resolvedStyle = DefaultTextStyle.of(context).style.merge(style);
    return Text.rich(
      TextSpan(
        style: resolvedStyle,
        children: [
          TextSpan(text: _formatAmount(price)),
          TextSpan(
            text: ' $somSign',
            style: TextStyle(fontFamily: somFontFamily),
          ),
        ],
      ),
      maxLines: maxLines,
      overflow: overflow ?? TextOverflow.clip,
    );
  }
}
