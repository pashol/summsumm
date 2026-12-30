import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Handle of the PDF scroll bar: a slim pill at rest that springs wider and
/// shows the page while it is dragged.
class PdfScrollHandle extends StatefulWidget {
  const PdfScrollHandle({
    required this.pageNumber,
    required this.pageCount,
    super.key,
  });

  /// Includes the touch area around the pill.
  static const size = Size(36, 72);

  final int? pageNumber;
  final int pageCount;

  @override
  State<PdfScrollHandle> createState() => _PdfScrollHandleState();
}

class _PdfScrollHandleState extends State<PdfScrollHandle> {
  static const _duration = Duration(milliseconds: 350);

  /// Overshoots a little, like the springs of Material 3 Expressive.
  static const _spring = Cubic(0.42, 1.67, 0.21, 0.90);

  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (pressed) HapticFeedback.selectionClick();
    setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerRight,
        children: [
          AnimatedContainer(
            duration: _duration,
            curve: _spring,
            width: _pressed ? 14 : 6,
            height: _pressed ? 64 : 48,
            margin: const EdgeInsets.only(right: 4),
            decoration: ShapeDecoration(
              color: _pressed ? colors.primary : colors.outline,
              shape: const StadiumBorder(),
            ),
          ),
          Positioned(
            right: PdfScrollHandle.size.width,
            child: IgnorePointer(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 150),
                opacity: _pressed ? 1 : 0,
                child: AnimatedScale(
                  duration: _duration,
                  curve: _spring,
                  scale: _pressed ? 1 : 0.6,
                  alignment: Alignment.centerRight,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: colors.primaryContainer,
                      shape: const StadiumBorder(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      child: Text(
                        '${widget.pageNumber ?? '–'} / ${widget.pageCount}',
                        maxLines: 1,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
