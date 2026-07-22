import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/workspace_provider.dart';
import '../theme/app_theme.dart';

/// This app uses package:provider/ChangeNotifier rather than Riverpod, so
/// there's no AsyncValue — this is the equivalent .when(data:, loading:,
/// error:) gate for WorkspaceProvider, used so a module screen never renders
/// against a still-loading or errored-out workspace (which is what produced
/// "blank" screens before: default-empty models rendered silently instead of
/// a loading spinner or a visible error).
class WorkspaceGate extends StatelessWidget {
  final WidgetBuilder builder;
  const WorkspaceGate({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final workspace = context.watch<WorkspaceProvider>();

    if (workspace.isLoading) {
      return const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()));
    }

    if (workspace.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AppColors.dangerText, size: 40),
              const SizedBox(height: 12),
              Text(workspace.errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.dangerText)),
            ],
          ),
        ),
      );
    }

    return builder(context);
  }
}
