import 'package:flutter/material.dart';

class EmployeeCard extends StatelessWidget {
  const EmployeeCard({
    super.key,
    required this.employee,
    this.details,
    this.onTap,
  });

  final Map employee;
  final Widget? details;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final inside = employee['in'] == true;
    final red = employee['redThisWeek'] == true;

    return Card(
      key: ValueKey('employee-${employee['id']}'),
      color: red
          ? const Color(0xFFFFE8E8)
          : Theme.of(context).colorScheme.surface,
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
                    child: Text(
                      employee['name'].toString(),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: red ? Colors.red.shade700 : null,
                      ),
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
                    child: Text(
                      inside ? 'IN' : 'OUT',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: inside
                            ? const Color(0xFF176C36)
                            : const Color(0xFF555555),
                      ),
                    ),
                  ),
                ],
              ),
              // if (details != null) ...[
              //   const SizedBox(height: 12),
              //   details!,
              // ],
            ],
          ),
        ),
      ),
    );
  }
}