import 'package:flutter/material.dart';

/// Tap-to-fill reason choices so people do not have to type a reason.
class QuickReasons extends StatelessWidget {
  const QuickReasons({
    super.key,
    required this.reasons,
    required this.onSelected,
    this.enabled = true,
  });

  final List<String> reasons;
  final ValueChanged<String> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final reason in reasons)
            ActionChip(
              label: Text(reason),
              onPressed: enabled ? () => onSelected(reason) : null,
            ),
        ],
      );
}
