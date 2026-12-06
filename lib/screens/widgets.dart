import 'package:flutter/material.dart';

import '../data/models.dart';
import '../format.dart';
import '../theme.dart';

/// The fajo symbol, same geometry as docs/brand/svg.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(26, 20),
    painter: _MarkPainter(Theme.of(context).colorScheme.onSurface),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 352)
      ..translate(-72, -120);
    Path note(List<double> p) => Path()
      ..addPolygon([
        for (var i = 0; i < p.length; i += 2) Offset(p[i], p[i + 1]),
      ], true);
    canvas.drawPath(
      note([192, 120, 424, 120, 392, 192, 160, 192]),
      Paint()..color = gold,
    );
    final ink = Paint()..color = color;
    canvas.drawPath(note([148, 220, 340, 220, 308, 292, 116, 292]), ink);
    canvas.drawPath(note([104, 320, 200, 320, 168, 392, 72, 392]), ink);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => oldDelegate.color != color;
}

/// Green card with the total of one currency.
class TotalCard extends StatelessWidget {
  const TotalCard({
    super.key,
    required this.currency,
    required this.total,
    this.bills,
    this.header,
    this.footer,
    this.slim = false,
    this.compact = false,
  });

  final Currency currency;
  final int total;
  final int? bills;
  final Widget? header;
  final String? footer;

  /// One line, for short screens or while typing.
  final bool slim;

  /// [header] beside the total instead of above it.
  final bool compact;

  Widget _amount(double size) => Semantics(
    liveRegion: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Text(
        formatInt(total),
        key: const ValueKey('total'),
        style: TextStyle(
          color: ivory,
          fontSize: size,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(color: ivory, fontSize: 12, letterSpacing: 1.2);
    final title = Text('TOTAL · ${currency.code}', style: label);
    final amount = _amount(slim ? 28 : 44);
    final count = bills == null
        ? null
        : Text('${formatInt(bills!)} billetes', style: label);
    if (compact && header != null) {
      // Tighter letters so both captions fit on one line of a narrow phone.
      const small = TextStyle(color: ivory, fontSize: 11);
      return Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
        padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
        decoration: BoxDecoration(
          color: green,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            // Capped, not flexible: a flex share it did not fill would stay
            // empty to the right of the total.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.4,
              ),
              child: FittedBox(fit: BoxFit.scaleDown, child: header),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      Text('TOTAL · ${currency.code}', style: small),
                      if (bills != null)
                        Text('${formatInt(bills!)} billetes', style: small),
                    ],
                  ),
                  Align(alignment: Alignment.centerRight, child: _amount(28)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      margin: EdgeInsets.fromLTRB(14, 0, 14, slim ? 4 : 10),
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: slim ? 4 : 14),
      decoration: BoxDecoration(
        color: green,
        borderRadius: BorderRadius.circular(slim ? 14 : 22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ...[header!, SizedBox(height: slim ? 2 : 12)],
          if (slim)
            Row(
              children: [
                Flexible(child: title), // wraps with large text
                const SizedBox(width: 12),
                Expanded(
                  child: Align(alignment: Alignment.centerRight, child: amount),
                ),
              ],
            )
          else ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [title, ?count],
            ),
            Align(alignment: Alignment.centerRight, child: amount),
          ],
          if (footer != null)
            Text(footer!, textAlign: TextAlign.end, style: label),
        ],
      ),
    );
  }
}
