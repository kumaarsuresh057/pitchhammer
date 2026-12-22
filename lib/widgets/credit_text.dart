import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class CreditText extends StatelessWidget {
  final int value;
  final TextStyle? style;
  final bool showSuffix;

  const CreditText(
    this.value, {
    super.key,
    this.style,
    this.showSuffix = true,
  });

  @override
  Widget build(BuildContext context) {
    final baseStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Text(
      showSuffix ? '${formatCredits(value)} cr' : formatCredits(value),
      style: baseStyle,
    );
  }
}
