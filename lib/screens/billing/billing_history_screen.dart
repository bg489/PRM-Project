import 'package:flutter/material.dart';

import '../../data/billing_models.dart';
import '../../services/app_data_service.dart';

class BillingHistoryScreen extends StatefulWidget {
  const BillingHistoryScreen({super.key});

  @override
  State<BillingHistoryScreen> createState() => _BillingHistoryScreenState();
}

class _BillingHistoryScreenState extends State<BillingHistoryScreen> {
  List<PaymentOrder> orders = const [];
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadHistory();
  }

  Future<void> loadHistory() async {
    try {
      final fetchedOrders = await AppDataService.fetchPaymentHistory();
      if (!mounted) return;
      setState(() {
        orders = fetchedOrders;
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

  Future<void> openInvoice(String invoiceId) async {
    try {
      final invoice = await AppDataService.fetchInvoice(invoiceId);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => _InvoiceDialog(invoice: invoice),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể tải hóa đơn: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Lịch sử thanh toán'),
        backgroundColor: const Color(0xFF7C3AED),
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: loadHistory,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (errorMessage != null)
                    _MessageCard(message: errorMessage!)
                  else if (orders.isEmpty)
                    const _MessageCard(message: 'Chưa có đơn thanh toán nào.')
                  else
                    ...orders.map((order) {
                      return _PaymentOrderCard(
                        order: order,
                        onInvoiceTap: order.invoiceId == null
                            ? null
                            : () => openInvoice(order.invoiceId!),
                      );
                    }),
                ],
              ),
      ),
    );
  }
}

class _PaymentOrderCard extends StatelessWidget {
  final PaymentOrder order;
  final VoidCallback? onInvoiceTap;

  const _PaymentOrderCard({required this.order, required this.onInvoiceTap});

  @override
  Widget build(BuildContext context) {
    final color = switch (order.paymentStatus) {
      'SUCCESS' => const Color(0xFF22C55E),
      'FAILED' => const Color(0xFFEF4444),
      _ => const Color(0xFFF59E0B),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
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
                  order.planName,
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  order.paymentStatus,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            order.workspaceName,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          _SmallRow(label: 'Số tiền', value: formatVnd(order.amount)),
          _SmallRow(label: 'Phương thức', value: order.paymentMethod),
          _SmallRow(label: 'Ngày tạo', value: order.createdAt ?? ''),
          if (order.invoiceCode != null)
            _SmallRow(label: 'Hóa đơn', value: order.invoiceCode!),
          if (onInvoiceTap != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onInvoiceTap,
                icon: const Icon(Icons.receipt_long_rounded),
                label: const Text('Xem hóa đơn'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SmallRow extends StatelessWidget {
  final String label;
  final String value;

  const _SmallRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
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
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InvoiceDialog extends StatelessWidget {
  final Invoice invoice;

  const _InvoiceDialog({required this.invoice});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text('Hóa đơn ${invoice.invoiceCode}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SmallRow(label: 'Workspace', value: invoice.workspaceName),
          _SmallRow(label: 'Gói', value: invoice.planName),
          _SmallRow(label: 'Người mua', value: invoice.userName),
          _SmallRow(label: 'Số tiền', value: formatVnd(invoice.amount)),
          _SmallRow(label: 'Ngày xuất', value: invoice.issuedAt ?? ''),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  final String message;

  const _MessageCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFF6B7280),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
