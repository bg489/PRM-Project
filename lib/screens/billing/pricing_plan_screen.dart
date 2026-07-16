import 'package:flutter/material.dart';

import '../../data/billing_models.dart';
import '../../data/mock_users.dart';
import '../../data/mock_workspaces.dart';
import '../../services/app_data_service.dart';
import 'checkout_screen.dart';

class PricingPlanScreen extends StatefulWidget {
  final MockUser user;
  final MockWorkspace workspace;

  const PricingPlanScreen({
    super.key,
    required this.user,
    required this.workspace,
  });

  @override
  State<PricingPlanScreen> createState() => _PricingPlanScreenState();
}

class _PricingPlanScreenState extends State<PricingPlanScreen> {
  List<SubscriptionPlan> plans = const [];
  WorkspaceSubscription? subscription;
  bool isLoading = true;
  String? errorMessage;

  bool get canUpgrade => widget.user.role != 'Member';

  @override
  void initState() {
    super.initState();
    loadBilling();
  }

  Future<void> loadBilling() async {
    try {
      final fetchedPlans = await AppDataService.fetchPlans();
      final fetchedSubscription =
          await AppDataService.fetchWorkspaceSubscription(widget.workspace.id);

      if (!mounted) return;
      setState(() {
        plans = fetchedPlans;
        subscription = fetchedSubscription;
        isLoading = false;
        errorMessage = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        errorMessage = error.toString();
      });
    }
  }

  Future<void> openCheckout(SubscriptionPlan plan) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          user: widget.user,
          workspace: widget.workspace,
          plan: plan,
        ),
      ),
    );

    if (updated == true) {
      await loadBilling();
    }
  }

  void showMemberMessage() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Member chỉ được xem gói. Hãy liên hệ Admin/Manager để nâng cấp.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Gói Workspace'),
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: loadBilling,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                children: [
                  _HeroCard(workspaceName: widget.workspace.name),
                  const SizedBox(height: 16),
                  if (errorMessage != null)
                    _ErrorCard(message: errorMessage!, onRetry: loadBilling)
                  else
                    ...plans.map((plan) {
                      final isCurrent = plan.id == subscription?.planId;
                      return _PlanCard(
                        plan: plan,
                        isCurrent: isCurrent,
                        canUpgrade: canUpgrade,
                        onTap: isCurrent
                            ? null
                            : canUpgrade
                            ? () => openCheckout(plan)
                            : showMemberMessage,
                      );
                    }),
                ],
              ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final String workspaceName;

  const _HeroCard({required this.workspaceName});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.workspace_premium_rounded, color: Colors.white),
          const SizedBox(height: 14),
          const Text(
            'Nâng cấp để mở khóa năng suất',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Workspace: $workspaceName',
            style: const TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final SubscriptionPlan plan;
  final bool isCurrent;
  final bool canUpgrade;
  final VoidCallback? onTap;

  const _PlanCard({
    required this.plan,
    required this.isCurrent,
    required this.canUpgrade,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = plan.isRecommended
        ? const Color(0xFF4F46E5)
        : const Color(0xFF2563EB);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isCurrent || plan.isRecommended
              ? accent
              : const Color(0xFFE5E7EB),
          width: isCurrent || plan.isRecommended ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.055),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.name,
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (plan.isRecommended)
                _Badge(label: 'Khuyên dùng', color: accent),
              if (isCurrent) ...[
                const SizedBox(width: 8),
                const _Badge(label: 'Đang dùng', color: Color(0xFF22C55E)),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            plan.description,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            plan.priceLabel,
            style: TextStyle(
              color: accent,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _LimitChip(
                icon: Icons.folder_rounded,
                label: '${plan.maxProjects} project',
              ),
              _LimitChip(
                icon: Icons.group_rounded,
                label: '${plan.maxMembers} member',
              ),
              _LimitChip(
                icon: Icons.task_alt_rounded,
                label: '${plan.maxTasks} task',
              ),
            ],
          ),
          const SizedBox(height: 14),
          _FeatureRow(label: 'Analytics', enabled: plan.allowAnalytics),
          _FeatureRow(label: 'WIP Limit', enabled: plan.allowWipLimit),
          _FeatureRow(
            label: 'Requirements Approval',
            enabled: plan.allowRequirementApproval,
          ),
          _FeatureRow(label: 'Attachment', enabled: plan.allowAttachment),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: isCurrent
                    ? const Color(0xFFE5E7EB)
                    : canUpgrade
                    ? accent
                    : const Color(0xFFE0E7FF),
                foregroundColor: isCurrent
                    ? const Color(0xFF6B7280)
                    : canUpgrade
                    ? Colors.white
                    : const Color(0xFF4338CA),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(fontWeight: FontWeight.w900),
              ),
              child: Text(
                isCurrent
                    ? 'Gói hiện tại'
                    : canUpgrade
                    ? 'Nâng cấp'
                    : 'Liên hệ Admin',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w900,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _LimitChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _LimitChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFF6B7280)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF374151),
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final String label;
  final bool enabled;

  const _FeatureRow({required this.label, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            enabled ? Icons.check_circle_rounded : Icons.cancel_rounded,
            color: enabled ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
            size: 19,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF374151),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: onRetry, child: const Text('Thử lại')),
        ],
      ),
    );
  }
}
