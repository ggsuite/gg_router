// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gg_once_per_cycle/gg_once_per_cycle.dart';

import '../gg_router.dart';

/// This [RouterDelegate] applies changes of the route tree to the application's
/// URI and applies the application's URI to the route tree. Assign an instance
/// of this delegate to a [Router]'s or [MaterialApp]'s routerDelegate.
///
/// ```
/// MaterialApp.router(
///   title: "GgRouterExample",
///   routerDelegate: GgRouterDelegate(child: ...),
///   routeInformationParser: GgRouteInformationParser(),
/// );
/// ```
class GgRouterDelegate extends RouterDelegate<RouteInformation>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<RouteInformation> {
  // ...........................................................................
  /// The constructor.
  GgRouterDelegate({
    required this.child,
    this.saveState,
    this.restoreState,
    this.defaultRoute,
    GgRouteTreeNode? root,
  }) : navigatorKey = GlobalKey<NavigatorState>() {
    _initRoot(root);
    _restoreState();
    _initSaveStateTrigger();
    _listenToChanges();
  }

  // ...........................................................................
  /// Call this function if the delegate is not needed anymore.
  @override
  void dispose() {
    _isDisposed = true;
    for (var element in _dispose.reversed) {
      element();
    }
    super.dispose();
  }

  // ...........................................................................
  /// The navigator key needed by [PopNavigatorRouterDelegateMixin].
  @override
  final GlobalKey<NavigatorState> navigatorKey;

  // ...........................................................................
  /// The child containing the routes which will build the route node tree.
  Widget child;

  // ...........................................................................
  /// Returns the root router node
  GgRouteTreeNode get root => _root;

  // ...........................................................................
  /// Set [saveState] to make the last state of the app automatically be safed.
  void Function(String state)? saveState;

  // ...........................................................................
  /// Set [restoreState] to make the last state of the app being restored.
  ///
  /// A state that cannot be read is reported to the error handler of the
  /// root node. The app then starts with the default route.
  Future<String?> Function()? restoreState;

  // ...........................................................................
  /// The default route loaded on beginning. The default route is ignored when
  /// a root node is specified in the constructor AND the root has already a
  /// staged child.
  final String? defaultRoute;

  // ...........................................................................
  /// Builds the widget tree.
  @override
  Widget build(BuildContext context) {
    final isFirstBuild = _context == null;
    _context = context;
    if (isFirstBuild && _root.hasGivenTree) {
      // The router reports the first URI on its own. It completes the one
      // the app was started with, so it must not add an entry.
      Router.neglect(context, () {});
    }

    return FutureBuilder(
      future: _restoreIsDone.future,
      builder: (context, _) {
        if (!_restoreIsDone.isCompleted) {
          return Container(key: const ValueKey('RouterDelegateLoadingScreen'));
        }

        return Semantics(
          container: true,
          explicitChildNodes: true,
          child: GgRouter.root(
            child: Overlay(
              initialEntries: [
                OverlayEntry(
                  builder: (context) {
                    return child;
                  },
                ),
              ],
            ),
            node: _root,
          ),
        );
      },
    );
  }

  // ...........................................................................
  @override
  RouteInformation get currentConfiguration => RouteInformation(uri: _root.uri);

  // ...........................................................................
  @override
  Future<void> setInitialRoutePath(RouteInformation configuration) {
    if (_restoreIsDone.isCompleted) {
      _applyInitialUri(configuration);
      return SynchronousFuture(null);
    }

    // Wait until restore is ready
    return _restoreIsDone.future.then((_) => _applyInitialUri(configuration));
  }

  // ...........................................................................
  @override
  Future<void> setNewRoutePath(RouteInformation configuration) {
    _root.navigateToUri(configuration.uri);

    // The browser is at this entry already. When the URI was completed, the
    // entry is replaced. Otherwise going back would lead here again. That
    // also holds when the completed URI is the position shown before.
    _historyPosition = _positionInHistory;
    final isCompleted = _canReplace && _root.uri != configuration.uri;
    if (isCompleted) {
      _notifyRouter();
    }
    return SynchronousFuture(null);
  }

  // ######################
  // Private
  // ######################

  // ...........................................................................
  final List<Function()> _dispose = [];
  late GgRouteTreeNode _root;
  void _initRoot(GgRouteTreeNode? root) {
    _root = root ?? GgRouteTreeNode(name: '_ROOT_');

    // The routes of a given tree are known. So there always is one to show.
    final route = defaultRoute ?? (_root.hasGivenTree ? '/' : null);
    if (_root.stagedChild == null && route != null) {
      _root.navigateTo(route);
    }
    _historyPosition = _positionInHistory;
  }

  // ...........................................................................
  void _listenToChanges() {
    final s = _root.onChange.listen((event) {
      _notifyRouter();
      _saveStateTrigger.trigger();
    });

    _dispose.add(s.cancel);
  }

  // ...........................................................................
  void _applyInitialUri(RouteInformation configuration) {
    final uri = configuration.uri;
    final hasPath = uri.pathSegments.isNotEmpty;

    // Without a path the restored state or the default route is shown. In a
    // given tree the query can name regions. Then the URI is a position.
    if (hasPath || (uri.hasQuery && _root.hasGivenTree)) {
      setNewRoutePath(configuration);
    } else if (uri.hasQuery) {
      _root.applyUriParams(uri);
    }

    // What is shown at the start belongs to the entry the browser is at
    _historyPosition = _positionInHistory;
  }

  // ...........................................................................
  /// The context below the router. It is null until the first build.
  BuildContext? _context;

  /// The position the last entry in the history of the browser stands for
  late String _historyPosition;

  // ...........................................................................
  /// The position within all regions that add entries to the history
  String get _positionInHistory => _root.activeRegions
      .where((e) => e.addsHistoryEntry)
      .map((e) => '${e.regionName}:${e.stagedChildPath}')
      .join('|');

  // ...........................................................................
  /// Returns true if the entry of the browser can be replaced: only with a
  /// given tree, and not before the router is built
  bool get _canReplace => _root.hasGivenTree && (_context?.mounted ?? false);

  bool _isDisposed = false;

  /// Is true while the router is to be told at the beginning of a frame
  bool _isReportScheduled = false;

  // ...........................................................................
  /// Has the URI updated.
  ///
  /// With a given tree the router is told once per frame. It reports once
  /// per frame, and whether it adds an entry or replaces the current one
  /// cannot be changed after it was told. So all changes of a frame are
  /// looked at together.
  void _notifyRouter() {
    if (!_canReplace) {
      _historyPosition = _positionInHistory;
      notifyListeners();
    } else if (!_isReportScheduled) {
      _isReportScheduled = true;
      WidgetsBinding.instance.scheduleFrameCallback((_) => _reportToRouter());
    }
  }

  // ...........................................................................
  /// Tells the router what has happened since it was told the last time.
  ///
  /// An entry is added when the position has changed in a region that adds
  /// entries to the history. Everything else replaces the current entry:
  /// changes in other regions, parameters and a URI that was completed.
  void _reportToRouter() {
    _isReportScheduled = false;
    if (_isDisposed) {
      return;
    }

    final position = _positionInHistory;
    final addsEntry = position != _historyPosition;
    _historyPosition = position;

    final context = _context!;
    if (addsEntry || !context.mounted) {
      notifyListeners();
    } else {
      Router.neglect(context, notifyListeners);
    }
  }

  // ...........................................................................
  final _restoreIsDone = Completer();

  // ...........................................................................
  void _restoreState() {
    final restore = restoreState;
    if (restore == null) {
      _restoreIsDone.complete();
      return;
    }

    // Whatever happens, the app must start
    unawaited(
      restore().then(_applyState).whenComplete(_restoreIsDone.complete),
    );
  }

  // ...........................................................................
  /// Takes over a saved state. One that cannot be read is reported.
  void _applyState(String? json) {
    if (json == null) {
      return;
    }

    try {
      _root.json = json;
    } on GgRouteTreeNodeError catch (error) {
      _root.setError(error);
    }
  }

  // ...........................................................................
  late GgOncePerCycle _saveStateTrigger;
  void _initSaveStateTrigger() {
    // The state is only put together when somebody wants to save it
    _saveStateTrigger = GgOncePerCycle(task: () => saveState?.call(_root.json));
  }
}
