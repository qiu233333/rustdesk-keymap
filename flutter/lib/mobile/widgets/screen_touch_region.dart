import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hbb/mobile/screen_touch_gesture.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';

class ScreenTouchRegion extends StatelessWidget {
  const ScreenTouchRegion({super.key, required this.ffi, required this.child});

  final FFI ffi;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      Size viewport() => Size(constraints.maxWidth,
          math.min(constraints.maxHeight, ffi.canvasModel.getSize().height));

      return RawGestureDetector(
        gestures: {
          ScreenTouchGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                  ScreenTouchGestureRecognizer>(
              () => ScreenTouchGestureRecognizer(), (instance) {
            instance
              ..isPositionAllowed = (position) {
                return !ffi.cursorModel.shouldBlock(position.dx, position.dy) &&
                    ffi.cursorModel.isInRemoteRect(position);
              }
              ..shouldPanCanvas = () {
                final canvas = ffi.canvasModel;
                final size = viewport();
                return !canvas.locked &&
                    (canvas.getDisplayWidth() * canvas.scale > size.width + 1 ||
                        canvas.getDisplayHeight() * canvas.scale >
                            size.height + 1);
              }
              ..onMouse = _sendMouse
              ..onCanvasPan = (delta) {
                _pan(delta, viewport());
              }
              ..onCanvasScale = (scale, focus, delta) {
                if (ffi.canvasModel.locked) return;
                ffi.canvasModel.updateScale(scale, focus - delta);
                _pan(delta, viewport());
              };
          }),
        },
        child: child,
      );
    });
  }

  Future<void> _sendMouse(ScreenTouchAction action, Offset position) async {
    final input = ffi.inputModel;
    switch (action) {
      case ScreenTouchAction.leftUp:
        await input.tapUp(MouseButtons.left);
        return;
      case ScreenTouchAction.scroll:
        if (!input.keyboardPerm || input.isViewOnly) return;
        await bind.sessionSendMouse(
            sessionId: ffi.sessionId,
            msg: json.encode(input.modify({
              'type': 'wheel',
              'x': position.dx.toInt().toString(),
              'y': position.dy.toInt().toString(),
            })));
        return;
      default:
        if (input.isViewOnly ||
            !await ffi.cursorModel.move(position.dx, position.dy)) return;
        switch (action) {
          case ScreenTouchAction.leftClick:
            await input.tap(MouseButtons.left);
            break;
          case ScreenTouchAction.rightClick:
            await input.tap(MouseButtons.right);
            break;
          case ScreenTouchAction.leftDown:
            await input.tapDown(MouseButtons.left);
            break;
          default:
            break;
        }
    }
  }

  void _pan(Offset delta, Size size) {
    final canvas = ffi.canvasModel;
    if (canvas.locked) return;
    final width = canvas.getDisplayWidth() * canvas.scale;
    final height = canvas.getDisplayHeight() * canvas.scale;
    final x = width <= size.width
        ? (size.width - width) / 2
        : (canvas.x + delta.dx).clamp(size.width - width, 0).toDouble();
    final y = height <= size.height
        ? (size.height - height) / 2
        : (canvas.y + delta.dy).clamp(size.height - height, 0).toDouble();
    canvas.panX(x - canvas.x);
    canvas.panY(y - canvas.y);
  }
}
