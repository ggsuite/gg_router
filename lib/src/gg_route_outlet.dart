// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:async';

import 'package:flutter/widgets.dart';

import 'gg_route_layer.dart';
import 'gg_route_tree_node.dart';
import 'gg_router.dart';

// #############################################################################
/// Builds the page of a route
typedef GgRoutePageBuilder = Widget Function(
  BuildContext context,
  GgRouteTreeNode node,
);

// #############################################################################
/// Places a page or a layer on the screen while it comes and goes.
///
/// It is called for every page all the time, also when nothing moves. Always
/// return the same kind of widgets, so that the state of [child] survives.
typedef GgRouteTransitionBuilder = Widget Function(
  BuildContext context,
  GgRouteTransition transition,
  Widget child,
);

// #############################################################################
/// Says how a page or a layer comes and goes
class GgRouteTransition {
  /// Constructor
  const GgRouteTransition({
    required this.node,
    required this.entering,
    required this.leaving,
    this.from,
    this.to,
    this.entersForward = true,
    this.leavesForward = true,
  });

  /// Creates an example transition for tests and docs: a page that has
  /// arrived and is not replaced.
  factory GgRouteTransition.example({
    GgRouteTreeNode? node,
    Animation<double>? entering,
    Animation<double>? leaving,
    GgRouteTreeNode? from,
    GgRouteTreeNode? to,
    bool? entersForward,
    bool? leavesForward,
  }) => GgRouteTransition(
    node: node ?? GgRouteTreeNode.newRoot(),
    entering: entering ?? kAlwaysCompleteAnimation,
    leaving: leaving ?? kAlwaysDismissedAnimation,
    from: from,
    to: to,
    entersForward: entersForward ?? true,
    leavesForward: leavesForward ?? true,
  );

  /// The node whose page is moved. For a layer the node it starts with.
  final GgRouteTreeNode node;

  /// Runs from 0 to 1 while the page appears. It runs back to 0 when the
  /// user turns around before the page has arrived, and for a layer when the
  /// layer is closed.
  final Animation<double> entering;

  /// Runs from 0 to 1 while the page is replaced by another one. It always is
  /// 0 for a layer.
  final Animation<double> leaving;

  /// The page that was shown before
  final GgRouteTreeNode? from;

  /// The page this one is replaced by
  final GgRouteTreeNode? to;

  /// Did the user go forward when the page appeared?
  final bool entersForward;

  /// Did the user go forward when the page was replaced?
  final bool leavesForward;
}

// #############################################################################
/// Shows the staged pages of a region of a given tree.
///
/// In contrast to a [GgRouter] the routes are not listed. The outlet takes
/// them from the tree, see [GgRouteTreeNode.fromTree], and builds the pages
/// with one [builder].
///
/// - A page replacing another one slides to the side, in the direction the
///   user goes.
/// - A layer slides over the page it was opened from and back when it is
///   closed. The pages behind remain as they are.
/// - Pages keep their state while they are visible, also during a transition.
///
/// The outlet fills the space it gets, which must be limited.
class GgRouteOutlet extends StatefulWidget {
  /// Constructor
  /// - [node] The root node of the region. By default the one of the next
  ///   router above.
  /// - [builder] Builds the page for a node
  /// - [pageTransition] Moves a page that replaces another one
  /// - [layerTransition] Moves a layer that is opened or closed
  /// - [coversBelow] Is what lies below a layer taken out of use while the
  ///   layer shows this page? By default it always is: it takes no touches,
  ///   has no focus and is not read out. A page that covers nothing should
  ///   be transparent where it lets touches through.
  /// - [duration] and [curve] The timing of all transitions. A layer that is
  ///   closed starts as fast as it does when it is opened.
  /// - [onMovingChange] Is called with true when transitions start and with
  ///   false when all of them have come to rest. It is not called while
  ///   widgets are built: what comes up then is told when the frame is done.
  ///   That also holds for the false of an outlet that is removed while
  ///   something moves. Whoever is told may be removed by then, too.
  const GgRouteOutlet({
    super.key,
    this.node,
    required this.builder,
    this.pageTransition = slideToSide,
    this.layerTransition = slideFromBottom,
    this.coversBelow = _coversAlways,
    this.duration = const Duration(milliseconds: 340),
    this.curve = const Cubic(0.32, 0.72, 0, 1),
    this.onMovingChange,
  });

  /// The root node of the region
  final GgRouteTreeNode? node;

  /// Builds the page for a node
  final GgRoutePageBuilder builder;

  /// Moves a page that replaces another one
  final GgRouteTransitionBuilder pageTransition;

  /// Moves a layer that is opened or closed
  final GgRouteTransitionBuilder layerTransition;

  /// Is what lies below a layer out of use while the layer shows [page]?
  final bool Function(GgRouteTreeNode page) coversBelow;

  /// The duration of all transitions
  final Duration duration;

  /// The curve of all transitions
  final Curve curve;

  /// Is called when transitions start and when all have come to rest
  final void Function(bool isMoving)? onMovingChange;

  // ...........................................................................
  /// Slides pages to the side in the direction the user goes
  static Widget slideToSide(
    BuildContext context,
    GgRouteTransition transition,
    Widget child,
  ) => _slide(transition, child, () {
    final start = transition.entersForward ? 1.0 : -1.0;
    final end = transition.leavesForward ? -1.0 : 1.0;
    return Offset(
      start * (1 - transition.entering.value) + end * transition.leaving.value,
      0,
    );
  });

  // ...........................................................................
  /// Slides a layer in from the bottom
  static Widget slideFromBottom(
    BuildContext context,
    GgRouteTransition transition,
    Widget child,
  ) =>
      _slide(transition, child, () => Offset(0, 1 - transition.entering.value));

  // ...........................................................................
  /// Slides a layer in from the top
  static Widget slideFromTop(
    BuildContext context,
    GgRouteTransition transition,
    Widget child,
  ) =>
      _slide(transition, child, () => Offset(0, transition.entering.value - 1));

  // ...........................................................................
  static bool _coversAlways(GgRouteTreeNode page) => true;

  // ...........................................................................
  static Widget _slide(
    GgRouteTransition transition,
    Widget child,
    Offset Function() offset,
  ) => AnimatedBuilder(
    animation: Listenable.merge([transition.entering, transition.leaving]),
    builder: (context, child) =>
        FractionalTranslation(translation: offset(), child: child),
    child: child,
  );

  // ...........................................................................
  @override
  State<GgRouteOutlet> createState() => _GgRouteOutletState();
}

// #############################################################################
/// A page being shown
class _Page {
  _Page({required this.node, required this.enter, required this.leave});

  final GgRouteTreeNode node;
  final AnimationController enter;
  final AnimationController leave;

  GgRouteTreeNode? from;
  GgRouteTreeNode? to;
  bool entersForward = true;
  bool leavesForward = true;

  /// The built page. It is kept, so that a transition does not rebuild it.
  late Widget content;

  bool get isLeaving => to != null;

  void dispose() {
    enter.dispose();
    leave.dispose();
  }
}

// #############################################################################
/// A layer being shown
class _Layer {
  _Layer({required this.start, required this.enter, required Curve curve})
    : entering = CurvedAnimation(
        parent: enter,
        curve: curve,
        reverseCurve: curve.flipped,
      );

  final GgRouteTreeNode start;
  final AnimationController enter;

  /// [enter] with its curve. A layer leaves as it came: fast at first, slow at
  /// the end.
  final CurvedAnimation entering;

  final List<_Page> pages = [];
  bool isClosing = false;

  /// Is it closing because a layer within it was opened? It stands still then,
  /// until that one covers it.
  bool isCovered = false;

  /// The page that is or becomes visible
  _Page get page => pages.lastWhere((e) => !e.isLeaving);

  void dispose() {
    entering.dispose();
    enter.dispose();
    for (final page in pages) {
      page.dispose();
    }
  }
}

// #############################################################################
class _GgRouteOutletState extends State<GgRouteOutlet>
    with TickerProviderStateMixin {
  // ...........................................................................
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setNode(widget.node ?? GgRouter.of(context).node.root);
  }

  // ...........................................................................
  @override
  void didUpdateWidget(GgRouteOutlet oldWidget) {
    super.didUpdateWidget(oldWidget);
    _setNode(widget.node ?? GgRouter.of(context).node.root);

    for (final layer in _layers) {
      for (final page in layer.pages.where((e) => !e.isLeaving)) {
        page.content = _buildContent(page.node);
      }
    }
  }

  // ...........................................................................
  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    _disposeLayers();
    _reportMoving(afterFrame: true);
    super.dispose();
  }

  // ...........................................................................
  @override
  Widget build(BuildContext context) => ClipRect(
    child: Stack(
      fit: StackFit.expand,
      children: [for (final layer in _layers) _buildLayer(context, layer)],
    ),
  );

  // ######################
  // Private
  // ######################

  GgRouteTreeNode? _node;
  StreamSubscription<void>? _subscription;

  /// The layers on the screen, the lowest first, including closing ones
  final List<_Layer> _layers = [];

  bool _isMoving = false;

  // ...........................................................................
  void _setNode(GgRouteTreeNode node) {
    if (identical(node, _node)) {
      return;
    }

    _node = node;
    unawaited(_subscription?.cancel());
    _subscription = node.onChange.listen((_) => _onRouteChange());
    _disposeLayers();
    _update(animate: false);
  }

  // ...........................................................................
  void _disposeLayers() {
    for (final layer in _layers) {
      layer.dispose();
    }
    _layers.clear();
  }

  // ...........................................................................
  void _onRouteChange() {
    final layers = _node!.layers;
    final visible = _layers.where((e) => !e.isClosing).toList();

    var isUnchanged = layers.length == visible.length;
    for (var i = 0; isUnchanged && i < layers.length; i++) {
      isUnchanged =
          identical(layers[i].start, visible[i].start) &&
          identical(layers[i].page, visible[i].page.node);
    }

    if (!isUnchanged) {
      setState(() => _update(animate: true));
    }
  }

  // ...........................................................................
  /// Brings the layers on the screen in line with the route
  void _update({required bool animate}) {
    final old = [..._layers];
    final next = <_Layer>[];

    for (final GgRouteLayer(:start, :page) in _node!.layers) {
      final existing = old.where((e) => identical(e.start, start)).firstOrNull;
      final layer = existing ?? _addLayer(start, animate: animate);
      _openLayer(layer);
      _showPage(layer, page, animate: animate && existing != null);
      next.add(layer);
    }

    for (final layer in old.where((e) => !next.contains(e))) {
      final start = layer.start;
      _closeLayer(
        layer,
        isCovered: next.any((e) => e.start.ancestors.contains(start)),
      );
    }

    // Without a transition the outlet is just being built
    _reportMoving(afterFrame: !animate);
  }

  // ...........................................................................
  /// Puts a new layer over all others, also over closing ones.
  ///
  /// One that comes back because a layer within it is closed is the exception.
  /// For the user it was below all the time: it is there at once, and the
  /// closing layer uncovers it.
  _Layer _addLayer(GgRouteTreeNode start, {required bool animate}) {
    final above = _layers.indexWhere((e) => e.start.ancestors.contains(start));
    final isBelow = above >= 0;
    final layer = _Layer(
      start: start,
      enter: _createController(isCompleted: !animate || isBelow),
      curve: widget.curve,
    );
    _layers.insert(isBelow ? above : _layers.length, layer);
    return layer;
  }

  // ...........................................................................
  void _openLayer(_Layer layer) {
    layer.isClosing = false;
    if (layer.isCovered) {
      layer.isCovered = false;
      layer.enter.value = 1;
    }
    if (!layer.enter.isCompleted) {
      _run(layer.enter.forward());
    }
  }

  // ...........................................................................
  void _closeLayer(_Layer layer, {required bool isCovered}) {
    if (layer.isClosing) {
      return;
    }

    layer
      ..isClosing = true
      ..isCovered = isCovered;
    unawaited(
      layer.enter.reverse().then((_) {
        if (mounted && layer.isClosing && _layers.contains(layer)) {
          setState(() => _layers.remove(layer));
          layer.dispose();
          _reportMoving();
        }
      }),
    );
  }

  // ...........................................................................
  void _showPage(_Layer layer, GgRouteTreeNode node, {required bool animate}) {
    final previous = layer.pages.isEmpty ? null : layer.page;
    if (identical(previous?.node, node)) {
      return;
    }

    final isForward = previous == null || node.isAfter(previous.node);
    final returning = layer.pages
        .where((e) => identical(e.node, node))
        .firstOrNull;

    if (returning != null) {
      // The page has not left completely. It turns around.
      returning.to = null;
      _run(returning.leave.reverse());
      _run(returning.enter.forward());
    } else {
      final page =
          _Page(
              node: node,
              enter: _createController(isCompleted: !animate),
              leave: _createController(isCompleted: false),
            )
            ..from = previous?.node
            ..entersForward = isForward
            ..content = _buildContent(node);
      layer.pages.add(page);
      if (animate) {
        _run(page.enter.forward());
      }
    }

    if (previous != null) {
      _leavePage(layer, previous, to: node, isForward: isForward);
    }
  }

  // ...........................................................................
  void _leavePage(
    _Layer layer,
    _Page page, {
    required GgRouteTreeNode to,
    required bool isForward,
  }) {
    // A page that has not arrived yet and is sent back to where it came from
    // goes back the way it came. A new transition from the start would make
    // it stand still until it has arrived.
    final turnsAround =
        !page.enter.isCompleted && page.entersForward != isForward;

    page
      ..to = to
      ..leavesForward = isForward;

    final leaving = turnsAround ? page.enter.reverse() : page.leave.forward();
    unawaited(
      leaving.then((_) {
        if (mounted && page.isLeaving && layer.pages.contains(page)) {
          setState(() => layer.pages.remove(page));
          page.dispose();
          _reportMoving();
        }
      }),
    );
  }

  // ...........................................................................
  /// Has it reported when a transition has come to rest
  void _run(TickerFuture transition) =>
      unawaited(transition.then((_) => _reportMoving()));

  // ...........................................................................
  AnimationController _createController({required bool isCompleted}) =>
      AnimationController(
        vsync: this,
        duration: widget.duration,
        value: isCompleted ? 1 : 0,
      );

  // ...........................................................................
  /// Tells the owner when transitions start and when all are finished.
  /// - [afterFrame] True while widgets are built or removed. The owner must
  ///   not be changed then, so it is told when the frame is done.
  void _reportMoving({bool afterFrame = false}) {
    final isMoving = _layers.any(
      (layer) =>
          layer.enter.isAnimating ||
          layer.pages.any((e) => e.enter.isAnimating || e.leave.isAnimating),
    );

    if (isMoving == _isMoving) {
      return;
    }
    _isMoving = isMoving;

    final report = widget.onMovingChange;
    if (afterFrame) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => report?.call(isMoving))
        ..ensureVisualUpdate();
    } else {
      report?.call(isMoving);
    }
  }

  // ...........................................................................
  Widget _buildContent(GgRouteTreeNode node) => GgRouterCore(
    node: node,
    child: Builder(builder: (context) => widget.builder(context, node)),
  );

  // ...........................................................................
  Widget _buildLayer(BuildContext context, _Layer layer) {
    final isCovered = _layers
        .skip(_layers.indexOf(layer) + 1)
        .any((e) => !e.isClosing && widget.coversBelow(e.page.node));

    return _Passive(
      key: ValueKey(layer),
      isPassive: isCovered || layer.isClosing,
      child: widget.layerTransition(
        context,
        GgRouteTransition(
          node: layer.start,
          entering: layer.isCovered ? kAlwaysCompleteAnimation : layer.entering,
          leaving: kAlwaysDismissedAnimation,
        ),
        Stack(
          fit: StackFit.expand,
          children: [for (final page in layer.pages) _buildPage(context, page)],
        ),
      ),
    );
  }

  // ...........................................................................
  Widget _buildPage(BuildContext context, _Page page) => _Passive(
    key: ValueKey(page),
    isPassive: page.isLeaving,
    child: widget.pageTransition(
      context,
      GgRouteTransition(
        node: page.node,
        entering: _curved(page.enter),
        leaving: _curved(page.leave),
        from: page.from,
        to: page.to,
        entersForward: page.entersForward,
        leavesForward: page.leavesForward,
      ),
      page.content,
    ),
  );

  // ...........................................................................
  Animation<double> _curved(AnimationController controller) =>
      controller.drive(CurveTween(curve: widget.curve));
}

// #############################################################################
/// Takes a page that is covered or on its way out of use without touching its
/// state
class _Passive extends StatelessWidget {
  const _Passive({super.key, required this.isPassive, required this.child});

  final bool isPassive;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: isPassive,
    child: ExcludeSemantics(
      excluding: isPassive,
      child: ExcludeFocus(excluding: isPassive, child: child),
    ),
  );
}
