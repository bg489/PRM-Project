import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/billing_models.dart';
import '../../data/mock_users.dart';
import '../../data/mock_workspaces.dart';
import '../../services/app_data_service.dart';
import '../../services/api_client.dart';
import '../../utils/app_notification_service.dart';
import 'payment_result_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final MockUser user;
  final MockWorkspace workspace;
  final SubscriptionPlan plan;

  const CheckoutScreen({
    super.key,
    required this.user,
    required this.workspace,
    required this.plan,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const String _sandboxMethod = 'VNPAY';

  PaymentOrder? order;
  bool isCreatingOrder = false;
  bool isConfirming = false;

  Future<PaymentOrder?> createOrder() async {
    setState(() {
      isCreatingOrder = true;
    });

    try {
      final created = await AppDataService.createCheckout(
        workspaceId: widget.workspace.id,
        planId: widget.plan.id,
        paymentMethod: _sandboxMethod,
      );
      if (!mounted) return null;
      setState(() {
        order = created;
        isCreatingOrder = false;
      });
      showMessage('Đã tạo đơn VNPay. Hãy mở mã QR để thanh toán.');
      return created;
    } catch (error) {
      if (!mounted) return null;
      setState(() {
        isCreatingOrder = false;
      });
      showMessage('Không thể tạo đơn VNPay: $error');
      return null;
    }
  }

  Future<void> openVnpayPayment() async {
    final currentOrder = order ?? await createOrder();
    if (!mounted || currentOrder == null) return;

    final paymentUrl = currentOrder.paymentUrl;
    if (paymentUrl == null || paymentUrl.isEmpty) {
      showMessage(
        'Đơn thanh toán chưa có URL VNPay. Kiểm tra cấu hình backend/.env.',
      );
      return;
    }

    final launched = await launchUrl(
      Uri.parse(paymentUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!mounted) return;
    if (!launched) {
      showMessage('Không thể mở cổng VNPay trên thiết bị này.');
    }
  }

  Future<void> confirmPayment() async {
    if (order == null) {
      await createOrder();
      if (!mounted || order == null) return;
    }

    setState(() {
      isConfirming = true;
    });

    try {
      final result = await AppDataService.confirmPayment(order!.id);
      if (!mounted) return;
      await AppNotificationService.showInstantNotification(
        'Thanh toán VNPay thành công',
        'Workspace ${widget.workspace.name} đã kích hoạt gói ${widget.plan.name}.',
        payload: 'billing:${widget.workspace.id}:${widget.plan.id}',
      );
      if (!mounted) return;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => PaymentResultScreen(
            isSuccess: true,
            workspace: widget.workspace,
            plan: widget.plan,
            invoice: result.invoice,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        isConfirming = false;
      });
      if (error is ApiException && error.statusCode == 409) {
        showMessage(
          'VNPay chưa xác nhận thanh toán. Hãy thanh toán QR rồi kiểm tra lại.',
        );
        return;
      }
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentResultScreen(
            isSuccess: false,
            workspace: widget.workspace,
            plan: widget.plan,
            errorMessage: error.toString(),
          ),
        ),
      );
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = isCreatingOrder || isConfirming;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Thanh toán VNPay'),
        backgroundColor: const Color(0xFF7C3AED),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
        children: [
          _SummaryCard(workspaceName: widget.workspace.name, plan: widget.plan),
          const SizedBox(height: 16),
          const _PaymentMethodCard(),
          const SizedBox(height: 16),
          if (order != null) _OrderCard(order: order!),
        ],
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        color: Colors.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.icon(
                onPressed: isBusy ? null : openVnpayPayment,
                icon: const Icon(Icons.receipt_long_rounded),
                label: Text(order == null ? 'Mở QR VNPay' : 'Mở lại QR VNPay'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF7C3AED),
                  side: const BorderSide(color: Color(0xFF7C3AED)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: isBusy ? null : confirmPayment,
                icon: isConfirming
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.verified_rounded),
                label: const Text('Kiểm tra kết quả thanh toán'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String workspaceName;
  final SubscriptionPlan plan;

  const _SummaryCard({required this.workspaceName, required this.plan});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Thông tin nâng cấp',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          _InfoRow(label: 'Workspace', value: workspaceName),
          _InfoRow(label: 'Gói', value: plan.name),
          _InfoRow(label: 'Chu kỳ', value: plan.billingCycle),
          _InfoRow(label: 'Số tiền', value: plan.priceLabel),
        ],
      ),
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  const _PaymentMethodCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Phương thức thanh toán',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE0E7FF)),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet_rounded,
                    color: Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VNPay QR',
                        style: TextStyle(
                          color: Color(0xFF111827),
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'App mở cổng VNPay thật bằng URL đã ký từ backend. Sau khi thanh toán QR thành công, workspace sẽ được đổi sang gói đã chọn.',
                        style: TextStyle(
                          color: Color(0xFF6B7280),
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ],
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

class _OrderCard extends StatelessWidget {
  final PaymentOrder order;

  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Đơn thanh toán đã tạo',
            style: TextStyle(
              color: Color(0xFF111827),
              fontWeight: FontWeight.w900,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 10),
          _InfoRow(label: 'Mã đơn', value: order.id),
          _InfoRow(label: 'Phương thức', value: order.paymentMethod),
          _InfoRow(label: 'Trạng thái', value: order.paymentStatus),
          _InfoRow(label: 'Số tiền', value: formatVnd(order.amount)),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF6B7280),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Color(0xFF111827),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(24),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withOpacity(0.055),
        blurRadius: 16,
        offset: const Offset(0, 7),
      ),
    ],
  );
}
