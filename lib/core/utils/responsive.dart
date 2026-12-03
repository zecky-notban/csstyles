import 'package:flutter/widgets.dart';

enum FormFactor {
  compact,
  medium,
  expanded;

  static FormFactor fromWidth(double width) {
    if (width < 600) {
      return FormFactor.compact;
    }
    if (width < 1024) {
      return FormFactor.medium;
    }
    return FormFactor.expanded;
  }

  bool get isCompact => this == FormFactor.compact;

  bool get isExpanded => this == FormFactor.expanded;
}

extension ResponsiveContext on BuildContext {
  FormFactor get formFactor =>
      FormFactor.fromWidth(MediaQuery.sizeOf(this).width);

  bool get isCompact => formFactor.isCompact;

  bool get isExpanded => formFactor.isExpanded;
}

class ResponsiveBuilder extends StatelessWidget {
  const ResponsiveBuilder({required this.builder, super.key});

  final Widget Function(BuildContext context, FormFactor formFactor) builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return builder(context, FormFactor.fromWidth(constraints.maxWidth));
      },
    );
  }
}
