import 'package:flutter/material.dart';

/// Tells native web views below it that something painted outside the route
/// stack (the attempt lock gate) currently covers the whole app.
///
/// Native web views (the GTK overlay on Linux, platform views on Android and
/// iOS) are painted above every Flutter layer, so any Flutter content that is
/// not a route — like the lock screen — would appear underneath them and never
/// receive taps. Widgets that host such views can hide themselves while
/// [covered] is true.
class PreviewCoverage extends InheritedWidget {
  const PreviewCoverage({
    required this.covered,
    required super.child,
    super.key,
  });

  final bool covered;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PreviewCoverage>()?.covered ??
      false;

  @override
  bool updateShouldNotify(PreviewCoverage oldWidget) =>
      oldWidget.covered != covered;
}
