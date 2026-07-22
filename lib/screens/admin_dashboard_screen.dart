import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/pending_approval_model.dart';
import '../models/user_model.dart';
import '../models/user_role.dart';
import '../providers/session_provider.dart';
import '../repositories/pending_approval_repository.dart';
import '../services/user_repository.dart';
import '../theme/app_theme.dart';

/// Spark-plan-friendly stand-in for an email-verification flow: instead of
/// sending a confirmation email, self-registered accounts land in
/// `pending_approvals` and wait here for an admin to Approve or Reject them
/// (see docs/FIRESTORE_SCHEMA.md and RegistrationScreen).
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _approvalRepo = PendingApprovalRepository();
  final _userRepo = UserRepository();

  Future<void> _approve(PendingApprovalModel request, String? managerUid) async {
    final adminUid = context.read<SessionProvider>().profile!.uid;
    await _userRepo.provisionUser(UserModel(
      uid: request.uid,
      email: request.email,
      username: request.username,
      agencyId: request.agencyId,
      role: UserRoleX.fromString(request.requestedRole),
      managerUid: managerUid,
    ));
    await _approvalRepo.approve(uid: request.uid, adminUid: adminUid, managerUid: managerUid);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${request.username} approved.'), backgroundColor: AppColors.successText),
    );
  }

  Future<void> _reject(PendingApprovalModel request) async {
    final adminUid = context.read<SessionProvider>().profile!.uid;
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => _RejectReasonDialog(username: request.username),
    );
    if (reason == null) return; // cancelled
    await _approvalRepo.reject(uid: request.uid, adminUid: adminUid, reason: reason.isEmpty ? null : reason);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${request.username} rejected.'), backgroundColor: AppColors.dangerText),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pending Approvals')),
      body: StreamBuilder<List<PendingApprovalModel>>(
        stream: _approvalRepo.watchPending(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Failed to load requests: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final requests = snapshot.data!;
          if (requests.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No pending registrations. New Manager/Advisor sign-ups will show up here.',
                  style: TextStyle(color: AppColors.textMuted),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(24),
            itemCount: requests.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final request = requests[index];
              return _ApprovalCard(
                request: request,
                onApprove: (managerUid) => _approve(request, managerUid),
                onReject: () => _reject(request),
              );
            },
          );
        },
      ),
    );
  }
}

class _ApprovalCard extends StatefulWidget {
  final PendingApprovalModel request;
  final Future<void> Function(String? managerUid) onApprove;
  final Future<void> Function() onReject;
  const _ApprovalCard({required this.request, required this.onApprove, required this.onReject});

  @override
  State<_ApprovalCard> createState() => _ApprovalCardState();
}

class _ApprovalCardState extends State<_ApprovalCard> {
  String? _selectedManagerUid;
  bool _busy = false;
  Stream<List<UserModel>>? _managersStream;

  @override
  void initState() {
    super.initState();
    if (widget.request.requestedRole == 'advisor') {
      _managersStream = UserRepository().watchManagersForAgency(widget.request.agencyId);
    }
  }

  Future<void> _handleApprove() async {
    setState(() => _busy = true);
    try {
      await widget.onApprove(_selectedManagerUid);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to approve: $e'), backgroundColor: AppColors.dangerText));
      }
    }
  }

  Future<void> _handleReject() async {
    try {
      await widget.onReject();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to reject: $e'), backgroundColor: AppColors.dangerText));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final isAdvisor = request.requestedRole == 'advisor';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.accent.withValues(alpha: 0.12),
                  child: Icon(
                    isAdvisor ? Icons.badge_outlined : Icons.supervisor_account_outlined,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(request.username, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      Text(request.email, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                    ],
                  ),
                ),
                Chip(label: Text(isAdvisor ? 'Advisor' : 'Manager'), backgroundColor: AppColors.background),
              ],
            ),
            const SizedBox(height: 12),
            Text('Agency: ${request.agencyId}', style: const TextStyle(fontSize: 13)),
            if (isAdvisor) ...[
              const SizedBox(height: 12),
              StreamBuilder<List<UserModel>>(
                stream: _managersStream,
                builder: (context, snapshot) {
                  final managers = snapshot.data ?? const <UserModel>[];
                  return DropdownButtonFormField<String>(
                    initialValue: _selectedManagerUid,
                    decoration: const InputDecoration(labelText: 'ASSIGN MANAGER (OPTIONAL)'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('No manager yet')),
                      for (final manager in managers)
                        DropdownMenuItem(value: manager.uid, child: Text(manager.username)),
                    ],
                    onChanged: (value) => setState(() => _selectedManagerUid = value),
                  );
                },
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : _handleReject,
                  icon: const Icon(Icons.close, color: AppColors.dangerText),
                  label: const Text('Reject', style: TextStyle(color: AppColors.dangerText)),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _busy ? null : _handleApprove,
                  icon: const Icon(Icons.check),
                  label: const Text('Approve'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RejectReasonDialog extends StatefulWidget {
  final String username;
  const _RejectReasonDialog({required this.username});

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Reject ${widget.username}?'),
      content: TextField(
        controller: _controller,
        decoration: const InputDecoration(labelText: 'Reason (optional)'),
        maxLines: 2,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.of(context).pop(_controller.text.trim()), child: const Text('Reject')),
      ],
    );
  }
}
