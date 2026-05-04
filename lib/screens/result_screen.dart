import 'package:flutter/material.dart';
import '../models/setup_step.dart';
import '../models/project_config.dart';
import '../services/file_service.dart';
import '../utils/helpers.dart';

class ResultScreen extends StatelessWidget {
  final List<SetupStep> steps;
  final ProjectConfig config;

  const ResultScreen({
    super.key,
    required this.steps,
    required this.config,
  });

  @override
  Widget build(BuildContext context) {
    final completedSteps = steps.where((s) => s.status == StepStatus.completed).length;
    final skippedSteps = steps.where((s) => s.status == StepStatus.skipped).length;
    final errorSteps = steps.where((s) => s.status == StepStatus.error).length;
    final totalSteps = steps.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Setup Results'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Summary Card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.assignment_turned_in,
                      size: 64,
                      color: Colors.green,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Setup Complete!',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$completedSteps of $totalSteps steps completed',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatChip(
                          Icons.check_circle,
                          Colors.green,
                          'Completed',
                          completedSteps.toString(),
                        ),
                        _buildStatChip(
                          Icons.skip_next,
                          Colors.orange,
                          'Skipped',
                          skippedSteps.toString(),
                        ),
                        _buildStatChip(
                          Icons.error,
                          Colors.red,
                          'Errors',
                          errorSteps.toString(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Configuration Summary
            const Text(
              'Configuration Summary',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  _buildConfigTile('Project Path', config.projectPath, Icons.folder),
                  const Divider(height: 1),
                  _buildConfigTile('App Name', config.appName.isNotEmpty ? config.appName : 'Not set', Icons.app_shortcut),
                  const Divider(height: 1),
                  _buildConfigTile('Bundle ID', config.bundleId.isNotEmpty ? config.bundleId : 'Not set', Icons.fingerprint),
                  const Divider(height: 1),
                  _buildConfigTile('Version', '${config.versionName}+${config.versionCode}', Icons.numbers),
                  const Divider(height: 1),
                  _buildConfigTile('Icon', config.iconPath != null ? 'Configured' : 'Not set', Icons.image),
                  const Divider(height: 1),
                  _buildConfigTile('Signing', config.keystorePath != null ? 'Configured' : 'Not set', Icons.verified_user),
                  const Divider(height: 1),
                  _buildConfigTile('Material Components', config.enableMaterialComponents ? 'Enabled' : 'Disabled', Icons.palette),
                  const Divider(height: 1),
                  _buildConfigTile('Multidex', config.enableMultidex ? 'Enabled' : 'Disabled', Icons.memory),
                  const Divider(height: 1),
                  _buildConfigTile('R8 Shrinking', config.enableR8 ? 'Enabled' : 'Disabled', Icons.compress),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Step Details
            const Text(
              'Step Details',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ...steps.map((step) => _buildStepDetailTile(step)),
            const SizedBox(height: 24),

            // Next Steps
            const Text(
              'Next Steps',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildNextStepTile(
                      '1',
                      'Build App Bundle',
                      'Run: flutter build appbundle',
                      Icons.build,
                    ),
                    const SizedBox(height: 12),
                    _buildNextStepTile(
                      '2',
                      'Upload to Play Store',
                      'Go to Google Play Console and upload the .aab file',
                      Icons.upload,
                    ),
                    const SizedBox(height: 12),
                    _buildNextStepTile(
                      '3',
                      'Test Release Build',
                      'Run: flutter run --release to test',
                      Icons.bug_report,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Build Button
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _buildAppBundle(context),
                icon: const Icon(Icons.build),
                label: const Text('Build App Bundle'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
                icon: const Icon(Icons.home),
                label: const Text('Back to Home'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildStatChip(IconData icon, Color color, String label, String count) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 28),
        ),
        const SizedBox(height: 8),
        Text(
          count,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey.shade600,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildConfigTile(String label, String value, IconData icon) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue),
      title: Text(label),
      subtitle: Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _buildStepDetailTile(SetupStep step) {
    Color statusColor;
    IconData statusIcon;
    String statusText;

    switch (step.status) {
      case StepStatus.completed:
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        statusText = 'Completed';
        break;
      case StepStatus.skipped:
        statusColor = Colors.orange;
        statusIcon = Icons.skip_next;
        statusText = 'Skipped';
        break;
      case StepStatus.error:
        statusColor = Colors.red;
        statusIcon = Icons.error;
        statusText = 'Error';
        break;
      case StepStatus.running:
        statusColor = Colors.blue;
        statusIcon = Icons.sync;
        statusText = 'Running';
        break;
      default:
        statusColor = Colors.grey;
        statusIcon = Icons.circle_outlined;
        statusText = 'Pending';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(step.icon, color: statusColor),
        title: Text(step.title),
        subtitle: step.errorMessage != null
          ? Text(
              step.errorMessage!,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            )
          : step.resultMessage != null
            ? Text(
                step.resultMessage!,
                style: const TextStyle(color: Colors.green, fontSize: 12),
              )
            : null,
        trailing: Chip(
          avatar: Icon(statusIcon, size: 16, color: statusColor),
          label: Text(
            statusText,
            style: TextStyle(color: statusColor, fontSize: 12),
          ),
          backgroundColor: statusColor.withOpacity(0.1),
          side: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildNextStepTile(String number, String title, String description, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.blue.shade100,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        Icon(icon, color: Colors.grey.shade400),
      ],
    );
  }

  Future<void> _buildAppBundle(BuildContext context) async {
    try {
      Helpers.showSnackBar(context, 'Building app bundle... This may take a while.');

      final result = await FileService.runCommand(
        FileService.getFlutterPath(),
        ['build', 'appbundle'],
        workingDirectory: config.projectPath,
      );

      if (result.exitCode == 0) {
        Helpers.showSnackBar(context, 'App bundle built successfully!');
      } else {
        Helpers.showSnackBar(
          context,
          'Build failed: ${result.stderr}',
          isError: true,
        );
      }
    } catch (e) {
      Helpers.showSnackBar(
        context,
        'Error building app bundle: $e',
        isError: true,
      );
    }
  }
}
