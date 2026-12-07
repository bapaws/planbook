import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_metrics.dart';

/// 日、周时间块的边缘拖拽滚动，周视图可同时横向滚动。
class TaskTimeBlockAutoScroller {
  TaskTimeBlockAutoScroller(
    this._verticalController, {
    this.horizontalController,
  }) {
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointerEvent);
  }

  final ScrollController _verticalController;
  final ScrollController? horizontalController;
  PointerEvent? _pointer;
  Timer? _timer;
  Offset _step = Offset.zero;
  ({
    Offset feedbackOffset,
    double bottomInset,
    bool scrollVertically,
    ValueChanged<Offset> onScroll,
    ValueChanged<Offset>? onPointerMove,
  })?
  _drag;

  Offset? get pointerPosition => _pointer?.position;

  void update({
    required Offset feedbackOffset,
    required double bottomInset,
    required ValueChanged<Offset> onScroll,
    ValueChanged<Offset>? onPointerMove,
    bool scrollVertically = true,
  }) {
    _drag = (
      feedbackOffset: feedbackOffset,
      bottomInset: bottomInset,
      scrollVertically: scrollVertically,
      onScroll: onScroll,
      onPointerMove: onPointerMove,
    );
    _updateStep();
  }

  void stop() {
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
      final drag = _drag;
      if (drag != null) drag.onPointerMove?.call(drag.feedbackOffset);
    } else if (event.pointer == previousPointer &&
        (event is PointerUpEvent || event is PointerCancelEvent)) {
      _pointer = null;
      stop();
    }
  }

  void _updateStep() {
    final drag = _drag;
    if (drag == null) return;
    final pointer = pointerPosition ?? drag.feedbackOffset;
    _step = Offset(
      _horizontalStep(pointer),
      drag.scrollVertically ? _verticalStep(pointer, drag.bottomInset) : 0,
    );
    if (_step == Offset.zero) {
      _stopTimer();
    } else {
      _timer ??= Timer.periodic(const Duration(milliseconds: 16), _scroll);
    }
  }

  RenderBox? _viewportOf(ScrollController? controller) {
    if (controller == null || !controller.hasClients) return null;
    final viewport = controller.position.context.notificationContext
        ?.findRenderObject();
    return viewport is RenderBox && viewport.hasSize ? viewport : null;
  }

  double _verticalStep(Offset pointer, double bottomInset) {
    final viewport = _viewportOf(_verticalController);
    if (viewport == null) return 0;
    final localY = viewport.globalToLocal(pointer).dy;
    const topEdge = TaskTimeBlockMetrics.autoScrollEdgeExtent;
    final bottomEdge =
        topEdge +
        TaskTimeBlockMetrics.autoScrollBottomExtraExtent +
        bottomInset;
    final bottomStart = viewport.size.height - bottomEdge;
    const maxStep = TaskTimeBlockMetrics.autoScrollMaxStep;

    if (localY < topEdge) {
      return -maxStep * (1 - (localY / topEdge).clamp(0.0, 1.0));
    }
    return maxStep * ((localY - bottomStart) / bottomEdge).clamp(0.0, 1.0);
  }

  double _horizontalStep(Offset pointer) {
    final controller = horizontalController;
    if (controller == null) return 0;
    final viewport = _viewportOf(controller);
    if (viewport == null || viewport.size.width == 0) return 0;
    final position = controller.position;
    if (!position.hasContentDimensions ||
        position.minScrollExtent == position.maxScrollExtent) {
      return 0;
    }

    final width = viewport.size.width;
    final edge = math.min(40, width / 3);
    final x = viewport.globalToLocal(pointer).dx;
    final fromStart = position.axisDirection == AxisDirection.left
        ? width - x
        : x;
    final backward = (1 - fromStart / edge).clamp(0.0, 1.0);
    final forward = (1 - (width - fromStart) / edge).clamp(0.0, 1.0);
    return TaskTimeBlockMetrics.autoScrollMaxStep * (forward - backward);
  }

  void _scroll(Timer _) {
    final drag = _drag;
    if (drag == null) {
      stop();
      return;
    }
    final scrolledVertically = _scrollBy(_verticalController, _step.dy);
    final scrolledHorizontally = _scrollBy(horizontalController, _step.dx);
    if (scrolledVertically || scrolledHorizontally) {
      // 网格移动后，用同一个触点重新计算日期和时刻。
      drag.onScroll(drag.feedbackOffset);
    } else {
      _stopTimer();
    }
  }

  bool _scrollBy(ScrollController? controller, double step) {
    if (step == 0 || controller == null || !controller.hasClients) return false;
    final position = controller.position;
    if (!position.hasContentDimensions) return false;
    final next = (position.pixels + step).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (next == position.pixels) return false;
    controller.jumpTo(next);
    return true;
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }
}
