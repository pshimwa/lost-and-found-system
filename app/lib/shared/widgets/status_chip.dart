import 'package:app/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

String _statusDisplayLabel(String status) {
  final upper = status.toUpperCase();
  switch (upper) {
    case 'READY_FOR_PICKUP':
      return 'Ready for Pickup';
    case 'CLAIM_SUBMITTED':
      return 'Claims';
    case 'DELETED_BACKUP':
    case 'DELETED':
      return 'Deleted';
    default:
      return upper
          .toLowerCase()
          .split('_')
          .map(
            (part) => part.isEmpty
                ? part
                : '${part[0].toUpperCase()}${part.substring(1)}',
          )
          .join(' ');
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final upper = status.toUpperCase();
    final label = _statusDisplayLabel(upper);
    Color bg;
    Color fg = Colors.white;
    Widget? icon;

    switch (upper) {
      case 'RESOLVED':
      case 'VERIFIED':
      case 'READY_FOR_PICKUP':
        bg = AppColors.success;
        break;
      case 'NOTIFIED':
      case 'CLAIM_SUBMITTED':
      case 'MATCHED':
        bg = AppColors.accent;
        fg = AppColors.textPrimary;
        break;
      case 'ESCALATED':
      case 'ARCHIVED':
        bg = AppColors.danger;
        break;
      case 'DELETED':
      case 'DELETED_BACKUP':
        bg = AppColors.danger;
        icon = Icon(Icons.delete_outline, size: 16, color: fg);
        break;
      default:
        bg = AppColors.secondary;
    }

    return Chip(
      avatar: icon,
      label: Text(
        label,
        style: TextStyle(color: fg, fontWeight: FontWeight.w600),
      ),
      backgroundColor: bg,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
