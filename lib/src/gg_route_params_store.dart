// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

part of 'gg_route_tree_node.dart';

// #############################################################################
/// The parameters of a node.
///
/// The values are data of the tree. A [GgValue] per parameter gives them their
/// type and informs about changes. Values that have no JSON representation
/// stay out of the tree.
class _Params {
  _Params(this._node) {
    _initParams();
    _initOnChange();
    _initOnChangeTrigger();
  }

  // ...........................................................................
  GgValue<T> findOrCreateParam<T>({
    required T seed,
    required dynamic uriParam,
    required String name,
    T Function(String)? parse,
    String Function(T)? stringify,
  }) {
    // Find existing parameter
    var result = _params[name];

    // If param does not already exist, create it.
    if (result == null) {
      result = GgValue<T>(
        seed: seed,
        name: name,
        stringify: stringify,
        parse: parse,
      );

      final initialValue = uriParam ?? _stored[name];
      if (initialValue != null && !_assign(result, initialValue)) {
        print('Was not able to write uriParam $initialValue to param $name');
      }

      _params[name] = result;
      _listenToChanges(result);
      _write();
      _onChangeTrigger.trigger();
    } else {
      _checkType<T>(result);
    }

    // Return existing or created parameter
    return result as GgValue<T>;
  }

  // ...........................................................................
  /// Returns true, once dispose was called
  void dispose() {
    for (var element in _dispose.reversed) {
      element();
    }
    _dispose.clear();
  }

  // ...........................................................................
  /// Returns own param
  GgValue<T>? param<T>(String name) {
    final result = _params[name];
    if (result != null) {
      _checkType<T>(result);
    }

    return _params[name] as GgValue<T>?;
  }

  // ...........................................................................
  /// Returns true when a param with [name] is available.
  bool hasParam(String name) => _params.containsKey(name);

  // ...........................................................................
  /// All parameters by their names
  Map<String, GgValue> get values => _params;

  // ...........................................................................
  /// A stream that informs if any of the parameter changes
  Stream<void> get onChange => _onChange.stream;

  // ...........................................................................
  /// Takes over the values of the tree. A value that does not fit the
  /// parameter counts as absent.
  void read() {
    final stored = _stored;
    for (final MapEntry(key: name, value: param) in _params.entries) {
      final value = stored[name];
      if (_isSame(value, _toJson(param))) {
        continue;
      }

      if (value == null || !_assign(param, value)) {
        param.reset();
      }
    }
  }

  // ######################
  // Private
  // ######################

  final GgRouteTreeNode _node;

  // ...........................................................................
  /// The values stored in the tree
  Json get _stored => _RouteTree.read<Json>(_node.tree, 'params') ?? const {};

  // ...........................................................................
  /// Writes the values into the tree
  void _write() {
    final stored = _stored;
    final json = <String, dynamic>{...stored};
    for (final MapEntry(key: name, value: param) in _params.entries) {
      final value = _toJson(param);
      value == null ? json.remove(name) : json[name] = value;
    }

    final hasChanged =
        json.length != stored.length ||
        json.entries.any((e) => !_isSame(stored[e.key], e.value));

    if (hasChanged) {
      _node._writeRouteData('params', json.isEmpty ? null : json);
    }
  }

  // ...........................................................................
  /// Writes a value of the tree into a parameter. Returns false if the value
  /// does not fit. A double takes every number, since JSON knows only one
  /// kind.
  static bool _assign(GgValue param, Object value) {
    final isDouble = param is GgValue<double> && value is num;
    try {
      param.jsonDecodedValue = isDouble ? value.toDouble() : value;
      return true;
    } catch (_) {
      return false;
    }
  }

  // ...........................................................................
  /// Returns true if two JSON values are the same. NaN is not equal to
  /// itself, but nothing has changed when it is written again.
  static bool _isSame(Object? a, Object? b) =>
      a == b || (a is double && b is double && a.isNaN && b.isNaN);

  // ...........................................................................
  /// Returns the JSON value of a parameter or null if it has none
  static Object? _toJson(GgValue param) {
    try {
      return param.jsonDecodedValue as Object?;
    } on ArgumentError {
      return null;
    }
  }

  // ...........................................................................
  final List<Function()> _dispose = [];
  void _initParams() {
    _dispose.add(() {
      for (var element in _params.values) {
        element.dispose();
      }
      _params.clear();
    });
  }

  // ...........................................................................
  void _checkType<T>(GgValue param) {
    if (param is! GgValue<T>) {
      throw ArgumentError(
        'Error while retrieving param with name "${param.name}". '
        'The existing param has type "${param.value.runtimeType.toString()}" and not "${T.toString()}".',
      );
    }
  }

  // ...........................................................................
  final _params = <String, GgValue>{};

  // ...........................................................................
  final _onChange = StreamController<void>.broadcast();
  void _initOnChange() {
    _dispose.add(() => _onChange.close());
  }

  // ...........................................................................
  void _listenToChanges(GgValue param) {
    final toTree = param.syncStream.listen((_) => _write());
    final toListeners = param.stream.listen((_) => _onChangeTrigger.trigger());
    _dispose.add(toTree.cancel);
    _dispose.add(toListeners.cancel);
  }

  // ...........................................................................
  late GgOncePerCycle _onChangeTrigger;
  void _initOnChangeTrigger() {
    _onChangeTrigger = GgOncePerCycle(
      task: () {
        if (!_onChange.isClosed && _onChange.hasListener) {
          _onChange.add(null);
        }
      },
    );
    _dispose.add(_onChangeTrigger.dispose);
  }
}
