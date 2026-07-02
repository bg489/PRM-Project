import 'package:flutter/material.dart';

import '../../data/billing_models.dart';
import '../../data/mock_users.dart';
import '../../data/mock_workspaces.dart';
import '../../services/app_data_service.dart';

class WorkspacePlanStatusCard extends StatefulWidget {
  final MockUser user;
  final MockWorkspace workspace;
  final int projectCount;
  final int memberCount;
  final int taskCount;
  final VoidCallback onUpgradeTap;

  const WorkspacePlanStatusCard({
    super.key,
    required this.user,
    required this.workspace,
    required this.projectCount,
    required this.memberCount,
    required this.taskCount,
    required this.onUpgradeTap,
  });

  @override
  State<WorkspacePlanStatusCard> createState() =>
      _WorkspacePlanStatusCardState();
}

class _WorkspacePlanStatusCardState extends State<WorkspacePlanStatusCard> {
  WorkspaceSubscription? subscription;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadSubscription();
  }

  @override
  void didUpdateWidget(covariant WorkspacePlanStatusCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspace.id != widget.workspace.id) {
      loadSubscription();
    }
  }

  Future<void> loadSubscription() async {
    setState(() {
      isLoading = true;
    });

    try {
      final fetched = await AppDataService.fetchWorkspaceSubscription(
        widget.workspace.id,
      );
      if (!mounted) return;
      setState(() {
        subscription = fetched;
        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = subscription?.plan;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF312E81), Color(0xFF7C3AED)],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C3AED).withOpacity(0.25),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: isLoading
          ? const SizedBox(
              height: 84,
              child: Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.16),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Gói Workspace hiện tại',
                            style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            plan == null ? 'Chưa tải được gói' : plan.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (plan != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          plan.priceLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  subscription?.endDate == null
                      ? 'Hết hạn: chưa có dữ liệu'
                      : 'Hết hạn: ${subscription!.endDate}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _UsagePill(
                      label: 'Project',
                      value:
                          '${widget.projectCount}/${plan?.maxProjects ?? '-'}',
                    ),
                    const SizedBox(width: 8),
                    _UsagePill(
                      label: 'Member',
                      value: '${widget.memberCount}/${plan?.maxMembers ?? '-'}',
                    ),
                    const SizedBox(width: 8),
                    _UsagePill(
                      label: 'Task',
                      value: '${widget.taskCount}/${plan?.maxTasks ?? '-'}',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FeatureChip(
                      label: 'Analytics',
                      enabled: plan?.allowAnalytics == true,
                    ),
                    _FeatureChip(
                      label: 'WIP',
                      enabled: plan?.allowWipLimit == true,
                    ),
                    _FeatureChip(
                      label: 'Approval',
                      enabled: plan?.allowRequirementApproval == true,
                    ),
                    _FeatureChip(
                      label: 'Attachment',
                      enabled: plan?.allowAttachment == true,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: widget.onUpgradeTap,
                    icon: const Icon(Icons.upgrade_rounded),
                    label: Text(
                      widget.user.role == 'Member'
                          ? 'Xem gói / Liên hệ Admin'
                          : 'Nâng cấp gói',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF6D28D9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _UsagePill extends StatelessWidget {
  final String label;
  final String value;

  const _UsagePill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.13),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final String label;
  final bool enabled;

  const _FeatureChip({required this.label, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: enabled
            ? Colors.white.withOpacity(0.16)
            : Colors.black.withOpacity(0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            enabled ? Icons.lock_open_rounded : Icons.lock_rounded,
            size: 14,
            color: Colors.white,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
