import 'package:material_ui/material_ui.dart';

/// Lets every page tell the bottom bar what its "+" button should open.
/// A page registers in initState and unregisters in dispose.
abstract final class PageActions {
  static final Map<String, VoidCallback> _actions = {};

  static void register(String route, VoidCallback action) =>
      _actions[route] = action;

  static void unregister(String route, VoidCallback action) {
    if (_actions[route] == action) _actions.remove(route);
  }

  static VoidCallback? of(String route) => _actions[route];
}
