import 'package:flutter/material.dart';
import '../models/setup_step.dart';

class StepCard extends StatelessWidget {
  final SetupStep step;
  final VoidCallback? onTap;
  final VoidCallback? onSkip;
  final VoidCallback? onRun;
  final bool isExpanded;
  final Widget? child;

  const StepCard({
    super.key,
    required this.step,
    this.onTap,
    this.onSkip,
    this.onRun,
    this.isExpanded = false,
    this.child,
  });

  Color get _statusColor {
    switch (step.status) {
      case StepStatus.pending:
        return Colors.grey;
      case StepStatus.running:
        return Colors.blue;
      case StepStatus.completed:
        return Colors.green;
      case StepStatus.skipped:
        return Colors.orange;
      case StepStatus.error:
        return Colors.red;
    }
  }

  IconData get _statusIcon {
    switch (step.status) {
      case StepStatus.pending:
        return Icons.circle_outlined;
      case StepStatus.running:
        return Icons.sync;
      case StepStatus.completed:
        return Icons.check_circle;
      case StepStatus.skipped:
        return Icons.skip_next;
      case StepStatus.error:
        return Icons.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: isExpanded ? 4 : 1,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isExpanded 
          ? BorderSide(color: _statusColor, width: 2)
          : BorderSide.none,
      ),
      child: Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: _statusColor.withOpacity(0.1),
              child: Icon(step.icon, color: _statusColor),
            ),
            title: Text(
              step.title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(step.description),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (step.status == StepStatus.pending || step.status == StepStatus.error)
                  IconButton(
                    icon: const Icon(Icons.play_arrow, color: Colors.green),
                    onPressed: onRun,
                    tooltip: 'Run this step',
                  ),
                if (step.status == StepStatus.pending)
                  IconButton(
                    icon: const Icon(Icons.skip_next, color: Colors.orange),
                    onPressed: onSkip,
                    tooltip: 'Skip this step',
                  ),
                Icon(_statusIcon, color: _statusColor),
              ],
            ),
            onTap: onTap,
          ),
          if (isExpanded && child != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: child!,
            ),
          if (step.errorMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      step.errorMessage!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ),
            ),
          if (step.resultMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline, color: Colors.green),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      step.resultMessage!,
                      style: const TextStyle(color: Colors.green),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
