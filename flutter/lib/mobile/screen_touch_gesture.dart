import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

enum ScreenTouchAction { leftClick, rightClick, leftDown, move, leftUp, scroll }

enum _Motion {
  pending,
  drag,
  holdDrag,
  pan,
  twoPending,
  twoTap,
  scroll,
  scale,
  ignored
}

class ScreenTouchGestureRecognizer extends OneSequenceGestureRecognizer {
  ScreenTouchGestureRecognizer({super.debugOwner})
      : super(supportedDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
        });

  bool Function(Offset)? isPositionAllowed;
  bool Function()? shouldPanCanvas;
  Future<void> Function(ScreenTouchAction, Offset)? onMouse;
  ValueChanged<Offset>? onCanvasPan;
  void Function(double scale, Offset focus, Offset delta)? onCanvasScale;

  static const _holdDelay = Duration(milliseconds: 300);
  static const _slop = 8.0;
  final _positions = <int, Offset>{};
  final _starts = <int, Offset>{};
  final _acceptedPointers = <int>{};
  (int, ScreenTouchAction, Offset)? _pendingTap;
  _Motion _motion = _Motion.pending;
  Timer? _timer;
  int? _primary;
  Offset _origin = Offset.zero;
  Duration _downTime = Duration.zero;
  Offset _focus = Offset.zero;
  double _span = 0;
  bool _horizontalScroll = false;
  double _scrollRemainder = 0;
  Duration? _lastTapTime;
  Offset _lastTapPosition = Offset.zero;
  Future<void> _pendingMouse = Future.value();

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _positions[event.pointer] = event.localPosition;
    if (_positions.length == 1) {
      _acceptedPointers.clear();
      _pendingTap = null;
      _primary = event.pointer;
      _origin = event.localPosition;
      _downTime = event.timeStamp;
      _motion = isPositionAllowed?.call(_origin) == false
          ? _Motion.ignored
          : _Motion.pending;
      if (_motion == _Motion.pending) {
        _timer = Timer(_holdDelay, () {
          if (_motion != _Motion.pending) return;
          resolve(GestureDisposition.accepted);
          if (_motion != _Motion.pending) return;
          _motion = _Motion.holdDrag;
          _emit(ScreenTouchAction.leftDown, _origin);
        });
      }
      return;
    }
    _timer?.cancel();
    _timer = null;
    if (_motion == _Motion.ignored || _motion == _Motion.holdDrag) return;
    _endDrag();
    if (_positions.length != 2 ||
        isPositionAllowed?.call(event.localPosition) == false) {
      _motion = _Motion.ignored;
      return;
    }
    _motion = _Motion.twoPending;
    _starts
      ..clear()
      ..addAll(_positions);
    _focus = _focalPoint;
    _span = _distance;
    _scrollRemainder = 0;
  }

  Offset get _focalPoint =>
      (_positions.values.first + _positions.values.last) / 2;
  double get _distance =>
      (_positions.values.first - _positions.values.last).distance;

  @override
  void handleEvent(PointerEvent event) {
    if (!_positions.containsKey(event.pointer)) return;
    if (event is PointerCancelEvent) {
      _cancel();
      _positions.remove(event.pointer);
      stopTrackingPointer(event.pointer);
    } else if (event is PointerUpEvent) {
      _finish(event);
      _positions.remove(event.pointer);
      stopTrackingPointer(event.pointer);
    } else if (event is PointerMoveEvent) {
      final previous = _positions[event.pointer]!;
      _positions[event.pointer] = event.localPosition;
      if (_motion == _Motion.holdDrag) {
        if (event.pointer == _primary) {
          _emit(ScreenTouchAction.move, event.localPosition);
        }
      } else if (_motion == _Motion.twoTap) {
        if ((event.localPosition - _starts[event.pointer]!).distance > _slop) {
          _motion = _Motion.ignored;
        }
      } else if (_positions.length == 1) {
        _moveOne(event.localPosition, event.localPosition - previous);
      } else if (_positions.length == 2) {
        _moveTwo();
      }
    }
  }

  void _moveOne(Offset position, Offset delta) {
    final travel = position - _origin;
    if (_motion == _Motion.pending) {
      if (travel.distance > 4) {
        _timer?.cancel();
        _timer = null;
      }
      if (travel.distance <= _slop) return;
      resolve(GestureDisposition.accepted);
      if (_motion != _Motion.pending) return;
      _motion = shouldPanCanvas?.call() == true ? _Motion.pan : _Motion.drag;
      delta = travel;
      if (_motion == _Motion.drag) {
        _emit(ScreenTouchAction.leftDown, _origin);
      }
    }
    if (_motion == _Motion.drag) {
      _emit(ScreenTouchAction.move, position);
    } else if (_motion == _Motion.pan) {
      onCanvasPan?.call(delta);
    }
  }

  void _moveTwo() {
    if (_motion == _Motion.twoPending) {
      final travel =
          _positions.entries.map((e) => e.value - _starts[e.key]!).toList();
      if (travel.every((d) => d.distance > _slop)) {
        _classifyTwo();
      } else if (travel.any((d) => d.distance > _slop)) {
        // Wait for the other pointer's event before deciding that it is fixed.
        _timer ??= Timer(const Duration(milliseconds: 60), () {
          _classifyTwo();
          _moveTwo();
        });
      }
    }
    if (_motion != _Motion.scroll && _motion != _Motion.scale) return;
    final focus = _focalPoint;
    final span = _distance;
    if (_motion == _Motion.scroll) {
      final delta = focus - _focus;
      _scrollRemainder += (_horizontalScroll ? delta.dx : delta.dy) / 20;
      final ticks = _scrollRemainder.truncate();
      _scrollRemainder -= ticks;
      if (ticks != 0) {
        _emit(
            ScreenTouchAction.scroll,
            _horizontalScroll
                ? Offset(ticks.toDouble(), 0)
                : Offset(0, ticks.toDouble()));
      }
    } else if (_motion == _Motion.scale && _span > 0 && span > 0) {
      onCanvasScale?.call(span / _span, focus, focus - _focus);
    } else {
      return;
    }
    _focus = focus;
    _span = span;
  }

  void _classifyTwo() {
    if (_motion != _Motion.twoPending || _positions.length != 2) return;
    final travel =
        _positions.entries.map((e) => e.value - _starts[e.key]!).toList();
    resolve(GestureDisposition.accepted);
    if (_motion != _Motion.twoPending) return;
    _timer?.cancel();
    _timer = null;
    final a = travel.first;
    final b = travel.last;
    final sameDirection = a.distance > _slop &&
        b.distance > _slop &&
        a.dx * b.dx + a.dy * b.dy >= a.distance * b.distance * 0.5;
    _motion = sameDirection ? _Motion.scroll : _Motion.scale;
    if (sameDirection) {
      final delta = (a + b) / 2;
      _horizontalScroll = delta.dx.abs() > delta.dy.abs();
      _emit(ScreenTouchAction.move, _focus);
    }
  }

  void _finish(PointerUpEvent event) {
    _timer?.cancel();
    _timer = null;
    if (_motion == _Motion.holdDrag && event.pointer != _primary) return;
    if (_motion == _Motion.pending &&
        event.timeStamp - _downTime < _holdDelay) {
      final nearLastTap = _lastTapTime != null &&
          event.timeStamp - _lastTapTime! <= kDoubleTapTimeout &&
          (_origin - _lastTapPosition).distance <= _slop;
      if (!nearLastTap) _lastTapPosition = _origin;
      _lastTapTime = event.timeStamp;
      _tap(event.pointer, ScreenTouchAction.leftClick, _lastTapPosition);
    } else if (_motion == _Motion.twoPending) {
      final stayedStill = _positions.entries
          .every((e) => (e.value - _starts[e.key]!).distance <= _slop);
      _motion = stayedStill ? _Motion.twoTap : _Motion.ignored;
    } else if (_motion == _Motion.twoTap &&
        event.timeStamp - _downTime < _holdDelay) {
      _tap(event.pointer, ScreenTouchAction.rightClick, _origin);
    }
    if (event.pointer == _primary) _endDrag();
    if (_motion != _Motion.twoTap) _motion = _Motion.ignored;
  }

  void _endDrag() {
    if (_motion == _Motion.drag || _motion == _Motion.holdDrag) {
      _emit(ScreenTouchAction.leftUp, Offset.zero);
    }
  }

  void _cancel() {
    _timer?.cancel();
    _timer = null;
    _pendingTap = null;
    _lastTapTime = null;
    _endDrag();
    _motion = _Motion.ignored;
  }

  void _tap(int pointer, ScreenTouchAction action, Offset position) {
    if (_acceptedPointers.contains(pointer)) {
      _emit(action, position);
    } else {
      _pendingTap = (pointer, action, position);
    }
  }

  @override
  void acceptGesture(int pointer) {
    _acceptedPointers.add(pointer);
    final tap = _pendingTap;
    if (tap != null && tap.$1 == pointer) {
      _pendingTap = null;
      _emit(tap.$2, tap.$3);
    }
  }

  void _emit(ScreenTouchAction action, Offset position) {
    final callback = onMouse;
    if (callback == null) return;
    // Keep move/down/up ordered even when a bridge call completes after release.
    _pendingMouse = _pendingMouse
        .then((_) => callback(action, position))
        .catchError((Object error, StackTrace stack) {
      FlutterError.reportError(FlutterErrorDetails(
          exception: error, stack: stack, library: 'screen touch'));
    });
  }

  @override
  void rejectGesture(int pointer) {
    _cancel();
    if (_positions.remove(pointer) != null) stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _timer?.cancel();
    _timer = null;
    _starts.clear();
    _primary = null;
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  @override
  String get debugDescription => 'screen touch';
}
