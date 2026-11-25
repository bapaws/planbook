import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_metrics.dart';

/// 日、周时间块共用的纵向拖拽滚动。
class TaskTimeBlockAutoScroller {
  TaskTimeBlockAutoScroller(this._controller) {
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointerEvent);
  }

  final ScrollController _controller;
  PointerEvent? _pointer;
  Timer? _timer;
  double _step = 0;
  ({
    Object target,
    Offset feedbackOffset,
    double bottomInset,
    ValueChanged<Offset> onScroll,
  })?
  _drag;

  void update({
    required Object target,
    required Offset feedbackOffset,
    required double bottomInset,
    required ValueChanged<Offset> onScroll,
  }) {
    _drag = (
      target: target,
      feedbackOffset: feedbackOffset,
      bottomInset: bottomInset,
      onScroll: onScroll,
    );
    _updateStep();
  }

  void stop({Object? target}) {
    if (target != null && !identical(_drag?.target, target)) return;
    _drag = null;
    _stopTimer();
  }

  void dispose() {
    stop();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointerEvent);
  }

  void _onPointerEvent(PointerEvent event) {
    final previousPointer = _pointer?.pointer;
    if (_drag != null &&
        previousPointer != null &&
        event.pointer != previousPointer) {
      return;
    }
    if (event is PointerDownEvent || event is PointerMoveEvent) {
      _pointer = event;
      // 投放目标可能先收到同一次移动，更新触点后再判断边缘热区。
      _updateStep();
    } else if (event.pointer == previousPointer &&
        (event is PointerUpEvent || event is PointerCancelEvent)) {
      _pointer = null;
      stop();
    }
  }

  void _updateStep() {
    final drag = _drag;
    if (drag == null || !_controller.hasClients) return;
    final viewport = _controller.position.context.notificationContext
        ?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return;

    final pointer = _pointer?.position ?? drag.feedbackOffset;
    final localY = viewport.globalToLocal(pointer).dy;
    const topEdge = TaskTimeBlockMetrics.autoScrollEdgeExtent;
    final bottomEdge =
        topEdge +
        TaskTimeBlockMetrics.autoScrollBottomExtraExtent +
        drag.bottomInset;
    final bottomStart = viewport.size.height - bottomEdge;
    const maxStep = TaskTimeBlockMetrics.autoScrollMaxStep;

    if (localY < topEdge) {
      _step = -maxStep * (1 - (localY / topEdge).clamp(0.0, 1.0));
    } else if (localY > bottomStart) {
      _step = maxStep * ((localY - bottomStart) / bottomEdge).clamp(0.0, 1.0);
    } else {
      _stopTimer();
      return;
    }
    _timer ??= Timer.periodic(const Duration(milliseconds: 16), _scroll);
  }

  void _scroll(Timer _) {
    final drag = _drag;
    if (drag == null || !_controller.hasClients) {
      stop();
      return;
    }
    final position = _controller.position;
    final next = (position.pixels + _step).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (next == position.pixels) {
      _stopTimer();
      return;
    }
    _controller.jumpTo(next);
    // 网格移动了，同一个反馈位置需要换算为新的落点时刻。
    drag.onScroll(drag.feedbackOffset);
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }
}
