import 'package:flutter/material.dart';

class EmployeeCard extends StatelessWidget {
  const EmployeeCard({
    super.key,
    required this.employee,
    this.details,
    this.onTap,
    this.isMe = false,
    this.expanded,
  });

  final Map employee;
  final Widget? details;
  final VoidCallback? onTap;

  /// Marks the signed-in person's own row so they can find it quickly.
  final bool isMe;

  /// Non-null for a card that opens on tap; shows an arrow for its state.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final inside = employee['in'] == true;
    final red = employee['redThisWeek'] == true;

    return Card(
      key: ValueKey('employee-${employee['id']}'),
      color: red ? const Color(0xFFFFE8E8) : colors.surface,
      shape: isMe
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: colors.primary, width: 2),
            )
          : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            employee['name'].toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: red ? Colors.red.shade700 : null,
                            ),
                          ),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 8),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              child: Text(
                                'You',
                                style: TextStyle(
                                  color: colors.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    key: ValueKey('status-${employee['id']}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: inside
                          ? const Color(0xFFDCF5E3)
                          : const Color(0xFFEEEEEE),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (inside) ...[
                          const Icon(
                            Icons.check_circle,
                            size: 16,
                            color: Color(0xFF176C36),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          inside ? 'IN' : 'OUT',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: inside
                                ? const Color(0xFF176C36)
                                : const Color(0xFF555555),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (expanded != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      expanded! ? Icons.expand_less : Icons.expand_more,
                    ),
                  ],
                ],
              ),
              if (details != null) ...[
                const SizedBox(height: 12),
                details!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
