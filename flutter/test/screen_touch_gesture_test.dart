import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hbb/mobile/screen_touch_gesture.dart';
import 'package:flutter_test/flutter_test.dart';

Widget surface({
  required Future<void> Function(ScreenTouchAction, Offset) mouse,
  bool pan = false,
  ValueChanged<Offset>? onPan,
  void Function(double, Offset, Offset)? onScale,
  Widget? child,
}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          ScreenTouchGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                  ScreenTouchGestureRecognizer>(
              () => ScreenTouchGestureRecognizer(), (instance) {
            instance
              ..shouldPanCanvas = () {
                return pan;
              }
              ..onMouse = mouse
              ..onCanvasPan = onPan
              ..onCanvasScale = onScale;
          }),
        },
        child: child ?? const SizedBox.expand(),
      ),
    );

void main() {
  testWidgets('tap immediately, drag at fit, pan when zoomed and hold to drag',
      (tester) async {
    final events = <(ScreenTouchAction, Offset)>[];
    Future<void> mouse(ScreenTouchAction action, Offset position) async =>
        events.add((action, position));
    await tester.pumpWidget(surface(mouse: mouse));
    await tester.tapAt(const Offset(100, 100));
    await tester.pump();
    expect(events, [(ScreenTouchAction.leftClick, const Offset(100, 100))]);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(const Offset(103, 102));
    await tester.pump();
    expect(events.last, (ScreenTouchAction.leftClick, const Offset(100, 100)));
    expect(events, hasLength(2));

    events.clear();
    final drag = await tester.startGesture(const Offset(200, 200));
    await drag.moveTo(const Offset(230, 220));
    await drag.up();
    await tester.pump();
    expect(events, [
      (ScreenTouchAction.leftDown, const Offset(200, 200)),
      (ScreenTouchAction.move, const Offset(230, 220)),
      (ScreenTouchAction.leftUp, Offset.zero),
    ]);

    events.clear();
    final pans = <Offset>[];
    await tester.pumpWidget(surface(mouse: mouse, pan: true, onPan: pans.add));
    final pan = await tester.startGesture(const Offset(200, 200));
    await pan.moveBy(const Offset(30, 20));
    await pan.up();
    await tester.pump();
    expect(events, isEmpty);

    expect(pans, [const Offset(30, 20)]);

    final hold = await tester.startGesture(const Offset(200, 200));
    await tester.pump(const Duration(milliseconds: 300));
    final other = await tester.startGesture(const Offset(300, 200), pointer: 2);
    await other.moveBy(const Offset(40, 0));
    await other.up();
    await hold.moveBy(const Offset(30, 20));
    await hold.up();
    await tester.pump();
    expect(events, [
      (ScreenTouchAction.leftDown, const Offset(200, 200)),
      (ScreenTouchAction.move, const Offset(230, 220)),
      (ScreenTouchAction.leftUp, Offset.zero),
    ]);
    expect(pans, hasLength(1));
  });

  testWidgets('two fingers right click, scroll or pinch with a locked choice',
      (tester) async {
    final events = <(ScreenTouchAction, Offset)>[];
    final scales = <(double, Offset, Offset)>[];
    await tester.pumpWidget(surface(
      mouse: (action, position) async => events.add((action, position)),
      onScale: (scale, focus, delta) => scales.add((scale, focus, delta)),
    ));
    final first = await tester.startGesture(const Offset(200, 200), pointer: 1);
    final second =
        await tester.startGesture(const Offset(300, 200), pointer: 2);
    await first.up();
    await second.up();
    await tester.pump();
    expect(events, [(ScreenTouchAction.rightClick, const Offset(200, 200))]);

    for (final horizontal in [false, true]) {
      events.clear();
      final a = await tester.startGesture(const Offset(200, 200), pointer: 1);
      final b = await tester.startGesture(const Offset(300, 200), pointer: 2);
      final delta = horizontal ? const Offset(40, 0) : const Offset(0, 40);
      await a.moveBy(delta);
      await b.moveBy(delta);
      await tester.pump();
      expect(events, [
        (ScreenTouchAction.move, const Offset(250, 200)),
        (
          ScreenTouchAction.scroll,
          horizontal ? const Offset(2, 0) : const Offset(0, 2)
        ),
      ]);
      expect(scales, isEmpty);
      // Changing the separation after scrolling cannot turn into a pinch.
      await a.moveBy(const Offset(-40, 0));
      await b.moveBy(const Offset(40, 0));
      await a.up();
      await b.moveBy(const Offset(0, 50));
      await b.up();
      await tester.pump();
      expect(scales, isEmpty);
      expect(events.any((e) => e.$1 == ScreenTouchAction.leftDown), isFalse);
    }

    events.clear();
    final a = await tester.startGesture(const Offset(200, 200), pointer: 1);
    final b = await tester.startGesture(const Offset(300, 200), pointer: 2);
    await a.moveBy(const Offset(-20, 0));
    await b.moveBy(const Offset(20, 0));
    expect(scales.single.$1, closeTo(1.4, 0.001));
    await a.moveBy(const Offset(0, 30));
    await b.moveBy(const Offset(0, 30));
    await a.up();
    await b.up();
    await tester.pump();
    expect(scales.fold(Offset.zero, (Offset sum, e) => sum + e.$3),
        const Offset(0, 30));
    expect(events, isEmpty);

    scales.clear();
    final fixed = await tester.startGesture(const Offset(200, 200), pointer: 1);
    final moving =
        await tester.startGesture(const Offset(300, 200), pointer: 2);
    await moving.moveBy(const Offset(40, 0));
    await tester.pump(const Duration(milliseconds: 60));
    expect(scales.single.$1, closeTo(1.4, 0.001));
    await fixed.up();
    await moving.up();
    await tester.pump();
    expect(events, isEmpty);
  });

  testWidgets('release survives cancellation, second finger and removal',
      (tester) async {
    for (final end in ['cancel', 'second finger', 'remove']) {
      final events = <ScreenTouchAction>[];
      final pendingDown = Completer<void>();
      await tester.pumpWidget(surface(mouse: (action, position) async {
        events.add(action);
        if (action == ScreenTouchAction.leftDown) await pendingDown.future;
      }));
      final drag =
          await tester.startGesture(const Offset(200, 200), pointer: 1);
      await drag.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(events, [ScreenTouchAction.leftDown]);
      if (end == 'cancel') {
        await drag.cancel();
      } else if (end == 'second finger') {
        final second =
            await tester.startGesture(const Offset(300, 200), pointer: 2);
        await drag.up();
        await second.up();
      } else {
        await tester.pumpWidget(const SizedBox());
        await drag.up();
      }
      pendingDown.complete();
      await tester.pump();
      expect(
          events.where((e) => e == ScreenTouchAction.leftDown), hasLength(1));
      expect(events.where((e) => e == ScreenTouchAction.leftUp), hasLength(1));
      expect(events.indexOf(ScreenTouchAction.leftUp),
          greaterThan(events.indexOf(ScreenTouchAction.leftDown)));
      await tester.pumpWidget(const SizedBox());
    }

    final events = <ScreenTouchAction>[];
    var childTaps = 0;
    await tester.pumpWidget(surface(
      mouse: (action, position) async => events.add(action),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => childTaps++,
        child: const SizedBox.expand(),
      ),
    ));
    await tester.tapAt(const Offset(200, 200));
    await tester.pump();
    expect(childTaps, 1);
    expect(events, isEmpty);
  });
}
