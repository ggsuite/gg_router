// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'package:gg_value/gg_value.dart';

import 'gg_route_tree_node.dart';

// #############################################################################
/// Converts the position in a route tree into a URI and back.
///
/// The path is the one of the root node. Each active region adds a query
/// parameter with its name and its path. The parameters of all staged nodes
/// follow:
///
/// ```
/// /shop/cart?details=article/size&zoom=2
/// ```
///
/// A name stands for one thing only. Of two active regions or parameters
/// with the same name the first one is part of the URI, see
/// [GgRouteTreeNode.regionName].
extension GgRouteUri on GgRouteTreeNode {
  // ...........................................................................
  /// The URI of the current position. Call it on the root node.
  ///
  /// With a given tree, parameters having their initial value are left out.
  /// The text of a parameter is the one its `stringify` function returns. A
  /// `/` within a query value is not escaped.
  Uri get uri {
    final query = <String, String>{};
    for (final region in activeRegions.skip(1)) {
      query.putIfAbsent(region.regionName, () => region.stagedChildPath);
    }

    for (final param in _visibleParams.values) {
      final isNeeded = !hasGivenTree || param.value != param.seed;
      if (isNeeded) {
        query[param.name!] = _textOf(param);
      }
    }

    final segments = stagedChildPathSegments
        .where((e) => e != '_INDEX_')
        .toList();
    return Uri(
      // An absolute path is what the browser reports. The router of Flutter
      // compares both to find out whether an entry is new.
      pathSegments: hasGivenTree
          ? ['', if (segments.isEmpty) '', ...segments]
          : segments,
      query: query.isEmpty ? null : _encode(query),
    );
  }

  // ...........................................................................
  /// Navigates to the position described by [uri]. Call it on the root node.
  ///
  /// With a given tree
  ///
  /// - regions that may be closed are closed when [uri] does not name them,
  ///   other regions stay where they are,
  /// - parameters that are missing get their initial value,
  /// - a path that does not exist is followed as far as possible. What is
  ///   missing is reported to the [GgRouteTreeNode.errorHandler], and so
  ///   is a value a parameter cannot read.
  ///
  /// With a growing tree a route that is missing is created. An invalid name
  /// or a value a parameter cannot read is thrown as an error.
  void navigateToUri(Uri uri) {
    final query = {...uri.queryParameters};
    final errors = <GgRouteTreeNodeError>[];

    if (hasGivenTree) {
      _navigateRegion(uri.pathSegments, query, errors);
    } else {
      stagedChildPathSegments = uri.pathSegments;
    }

    _applyParams(query, errors);
    errors.forEach(setError);
  }

  // ...........................................................................
  /// Applies only the parameters of [uri]. The position does not change.
  ///
  /// A value a parameter cannot read is reported with a given tree and
  /// thrown with a growing one, as [navigateToUri] does.
  void applyUriParams(Uri uri) {
    final errors = <GgRouteTreeNodeError>[];
    _applyParams({...uri.queryParameters}, errors);
    errors.forEach(setError);
  }

  // ######################
  // Private
  // ######################

  // ...........................................................................
  /// The parameters of the staged nodes of all active regions. A name taken
  /// by a region or by a parameter of a region before is left out.
  Map<String, GgValue> get _visibleParams {
    final regions = activeRegions;
    final result = <String, GgValue>{};
    final taken = {for (final region in regions.skip(1)) region.regionName};

    for (final region in regions) {
      region.stagedParams.forEach((name, param) {
        if (!taken.contains(name)) {
          result.putIfAbsent(name, () => param);
        }
      });
    }
    return result;
  }

  // ...........................................................................
  /// Navigates within this region, then in the regions that became visible.
  /// The entries of the regions are taken out of [query].
  void _navigateRegion(
    List<String> path,
    Map<String, String> query,
    List<GgRouteTreeNodeError> errors,
  ) {
    stagedChildPathSegments = _existingPartOf(path, errors);

    for (final node in [this, ...stagedDescendants]) {
      for (final region in node.regions) {
        final regionPath = query.remove(region.regionName);
        if (regionPath != null) {
          region._navigateRegion(regionPath.split('/'), query, errors);
        } else if (region.isLayer) {
          region.close();
        }
      }
    }
  }

  // ...........................................................................
  List<String> _existingPartOf(
    List<String> path,
    List<GgRouteTreeNodeError> errors,
  ) {
    var node = this;
    final result = <String>[];
    for (final segment in path.where((e) => e.isNotEmpty)) {
      final child = node.child(segment);
      if (child == null) {
        errors.add(
          GgRouteTreeNodeError(
            id: 'GRC008510',
            message: 'Route "${node.path}" has no child named "$segment".',
            node: node,
          ),
        );
        break;
      }
      result.add(segment);
      node = child;
    }
    return result;
  }

  // ...........................................................................
  void _applyParams(
    Map<String, String> query,
    List<GgRouteTreeNodeError> errors,
  ) {
    final params = _visibleParams;
    final unknown = <String, String>{};

    query.forEach((name, value) {
      final param = params.remove(name);
      if (param == null) {
        unknown[name] = value;
        return;
      }

      try {
        param.stringValue = value;
      } on FormatException catch (e) {
        // A growing tree throws, as it always did
        if (!hasGivenTree) {
          rethrow;
        }
        errors.add(
          GgRouteTreeNodeError(
            id: 'GRC008511',
            message: 'The URI parameter "$name" is invalid: ${e.message}',
          ),
        );
      }
    });

    if (hasGivenTree) {
      for (final param in params.values) {
        param.value = param.seed;
      }
    }

    uriParams = unknown;
  }

  // ...........................................................................
  static String _textOf(GgValue param) {
    try {
      return param.stringValue;
    } on ArgumentError {
      return param.value.toString();
    }
  }

  // ...........................................................................
  /// Slashes are allowed in a query. Paths remain readable that way.
  static String _encode(Map<String, String> query) {
    String encode(String text) =>
        Uri.encodeQueryComponent(text).replaceAll('%2F', '/');

    return query.entries
        .map((e) => '${encode(e.key)}=${encode(e.value)}')
        .join('&');
  }
}
