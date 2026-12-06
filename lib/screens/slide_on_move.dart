import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';

/// Slides its child from the old place when a [Column] reorders it. A child
/// going up wears a gold outline on the way. Must be a direct child of it.
class SlideOnMove extends StatefulWidget {
  const SlideOnMove({super.key, required this.child});

  final Widget child;

  @override
  State<SlideOnMove> createState() => _SlideOnMoveState();
}

class _SlideOnMoveState extends State<SlideOnMove>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
    value: 1,
  );

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SlideBox(
    move: _move,
    enabled: !MediaQuery.disableAnimationsOf(context),
    child: widget.child,
  );
}

class _SlideBox extends SingleChildRenderObjectWidget {
  const _SlideBox({required this.move, required this.enabled, super.child});

  final AnimationController move;
  final bool enabled;

  @override
  _RenderSlide createRenderObject(BuildContext context) =>
      _RenderSlide(move, enabled);

  @override
  void updateRenderObject(BuildContext context, _RenderSlide renderObject) =>
      renderObject.enabled = enabled;
}

// A render object, because only at paint time is the new place already known:
// measuring after the frame would flash the row at its destination first.
class _RenderSlide extends RenderProxyBox {
  _RenderSlide(this.move, this.enabled);

  final AnimationController move;
  bool enabled;

  double? _top;
  double _from = 0;
  bool _starting = false;

  double get _shift => _starting
      ? _from
      : _from * (1 - Curves.easeInOutCubic.transform(move.value));

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    move.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    move.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final top = (parentData! as BoxParentData).offset.dy;
    final last = _top;
    _top = top;
    if (enabled && last != null && last != top) {
      _from = last + _shift - top;
      _starting = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _starting = false;
        if (attached) move.forward(from: 0);
      });
    }
    final at = offset.translate(0, _shift);
    super.paint(context, at);
    if (_from > 0 && (_starting || move.isAnimating)) {
      context.canvas.drawRRect(
        RRect.fromLTRBR(
          at.dx + 1,
          at.dy + 1,
          at.dx + size.width - 1,
          at.dy + size.height - 5, // above the card's bottom margin
          const Radius.circular(15),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = gold,
      );
    }
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.translateByDouble(0, _shift, 0, 1);
}
