import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/pending_approval_model.dart';
import '../providers/session_provider.dart';
import '../repositories/pending_approval_repository.dart';
import '../theme/app_theme.dart';

/// Shown when a Firebase Auth user has no matching `users/{uid}` Firestore
/// document — either they registered and are waiting on (or were declined
/// for) admin approval (see RegistrationScreen/AdminDashboardScreen), or an
/// admin hasn't provisioned them yet. Fail closed and explain why, instead of
/// silently dropping them onto a broken/empty app shell.
class NotProvisionedScreen extends StatelessWidget {
  const NotProvisionedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    final uid = session.firebaseUid;

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: uid == null
                  ? const _PendingContent(status: null, note: null)
                  : StreamBuilder<PendingApprovalModel?>(
                      stream: PendingApprovalRepository().watchOwn(uid),
                      builder: (context, snapshot) {
                        return _PendingContent(status: snapshot.data?.status, note: snapshot.data?.reviewNote);
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingContent extends StatelessWidget {
  final ApprovalStatus? status;
  final String? note;
  const _PendingContent({required this.status, required this.note});

  @override
  Widget build(BuildContext context) {
    final rejected = status == ApprovalStatus.rejected;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          rejected ? Icons.cancel_outlined : Icons.hourglass_top_rounded,
          size: 44,
          color: rejected ? AppColors.dangerText : AppColors.textMuted,
        ),
        const SizedBox(height: 16),
        Text(
          rejected ? 'Registration Declined' : 'Account Not Yet Provisioned',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          rejected
              ? 'An admin declined this registration request.'
                  '${(note != null && note!.isNotEmpty) ? ' Reason: $note' : ''}'
              : 'Your login was successful, but no agency profile has been set up for this '
                  'account yet. An admin needs to approve your registration before you can continue.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () => context.read<SessionProvider>().signOut(),
          icon: const Icon(Icons.logout),
          label: const Text('Sign Out'),
        ),
      ],
    );
  }
}
