class SubscriptionPlan {
  final String id;
  final String name;
  final String description;
  final double price;
  final String billingCycle;
  final int maxProjects;
  final int maxMembers;
  final int maxTasks;
  final bool allowAnalytics;
  final bool allowWipLimit;
  final bool allowRequirementApproval;
  final bool allowAttachment;
  final bool isActive;

  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.billingCycle,
    required this.maxProjects,
    required this.maxMembers,
    required this.maxTasks,
    required this.allowAnalytics,
    required this.allowWipLimit,
    required this.allowRequirementApproval,
    required this.allowAttachment,
    required this.isActive,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    return SubscriptionPlan(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      price:
          (json['price'] as num?)?.toDouble() ??
          double.tryParse(json['price']?.toString() ?? '') ??
          0,
      billingCycle: json['billingCycle']?.toString() ?? 'MONTHLY',
      maxProjects: (json['maxProjects'] as num?)?.toInt() ?? 0,
      maxMembers: (json['maxMembers'] as num?)?.toInt() ?? 0,
      maxTasks: (json['maxTasks'] as num?)?.toInt() ?? 0,
      allowAnalytics: json['allowAnalytics'] == true,
      allowWipLimit: json['allowWipLimit'] == true,
      allowRequirementApproval: json['allowRequirementApproval'] == true,
      allowAttachment: json['allowAttachment'] == true,
      isActive: json['isActive'] != false,
    );
  }

  bool get isFree => price <= 0;
  bool get isRecommended => name.toLowerCase() == 'team';

  String get priceLabel {
    if (isFree) return 'Miễn phí';
    return '${formatVnd(price)}/${billingCycle == 'YEARLY' ? 'năm' : 'tháng'}';
  }
}

class WorkspaceSubscription {
  final String? id;
  final String workspaceId;
  final String planId;
  final String status;
  final String? startDate;
  final String? endDate;
  final SubscriptionPlan plan;

  const WorkspaceSubscription({
    required this.id,
    required this.workspaceId,
    required this.planId,
    required this.status,
    required this.startDate,
    required this.endDate,
    required this.plan,
  });

  factory WorkspaceSubscription.fromJson(Map<String, dynamic> json) {
    return WorkspaceSubscription(
      id: json['id']?.toString(),
      workspaceId: json['workspaceId']?.toString() ?? '',
      planId: json['planId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'ACTIVE',
      startDate: json['startDate']?.toString(),
      endDate: json['endDate']?.toString(),
      plan: SubscriptionPlan.fromJson(
        json['plan'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }
}

class PaymentOrder {
  final String id;
  final String userId;
  final String workspaceId;
  final String workspaceName;
  final String planId;
  final String planName;
  final SubscriptionPlan? plan;
  final double amount;
  final String paymentMethod;
  final String paymentStatus;
  final String? transactionCode;
  final String? invoiceId;
  final String? invoiceCode;
  final String? createdAt;
  final String? paymentUrl;

  const PaymentOrder({
    required this.id,
    required this.userId,
    required this.workspaceId,
    required this.workspaceName,
    required this.planId,
    required this.planName,
    required this.plan,
    required this.amount,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.transactionCode,
    required this.invoiceId,
    required this.invoiceCode,
    required this.createdAt,
    this.paymentUrl,
  });

  factory PaymentOrder.fromJson(Map<String, dynamic> json) {
    return PaymentOrder(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      workspaceName: json['workspaceName']?.toString() ?? '',
      planId: json['planId']?.toString() ?? '',
      planName: json['planName']?.toString() ?? '',
      plan: json['plan'] is Map<String, dynamic>
          ? SubscriptionPlan.fromJson(json['plan'] as Map<String, dynamic>)
          : null,
      amount:
          (json['amount'] as num?)?.toDouble() ??
          double.tryParse(json['amount']?.toString() ?? '') ??
          0,
      paymentMethod: json['paymentMethod']?.toString() ?? 'VNPAY',
      paymentStatus: json['paymentStatus']?.toString() ?? 'PENDING',
      transactionCode: json['transactionCode']?.toString(),
      invoiceId: json['invoiceId']?.toString(),
      invoiceCode: json['invoiceCode']?.toString(),
      createdAt: json['createdAt']?.toString(),
      paymentUrl: json['paymentUrl']?.toString(),
    );
  }
}

class Invoice {
  final String id;
  final String paymentOrderId;
  final String workspaceId;
  final String workspaceName;
  final String userId;
  final String userName;
  final String invoiceCode;
  final double amount;
  final String? paymentMethod;
  final String? transactionCode;
  final String planName;
  final SubscriptionPlan? plan;
  final String? issuedAt;

  const Invoice({
    required this.id,
    required this.paymentOrderId,
    required this.workspaceId,
    required this.workspaceName,
    required this.userId,
    required this.userName,
    required this.invoiceCode,
    required this.amount,
    required this.paymentMethod,
    required this.transactionCode,
    required this.planName,
    required this.plan,
    required this.issuedAt,
  });

  factory Invoice.fromJson(Map<String, dynamic> json) {
    return Invoice(
      id: json['id']?.toString() ?? '',
      paymentOrderId: json['paymentOrderId']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      workspaceName: json['workspaceName']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      userName: json['userName']?.toString() ?? '',
      invoiceCode: json['invoiceCode']?.toString() ?? '',
      amount:
          (json['amount'] as num?)?.toDouble() ??
          double.tryParse(json['amount']?.toString() ?? '') ??
          0,
      paymentMethod: json['paymentMethod']?.toString(),
      transactionCode: json['transactionCode']?.toString(),
      planName: json['planName']?.toString() ?? '',
      plan: json['plan'] is Map<String, dynamic>
          ? SubscriptionPlan.fromJson(json['plan'] as Map<String, dynamic>)
          : null,
      issuedAt: json['issuedAt']?.toString(),
    );
  }
}

class PaymentConfirmationResult {
  final PaymentOrder order;
  final WorkspaceSubscription? subscription;
  final Invoice? invoice;

  const PaymentConfirmationResult({
    required this.order,
    required this.subscription,
    required this.invoice,
  });

  factory PaymentConfirmationResult.fromJson(Map<String, dynamic> json) {
    return PaymentConfirmationResult(
      order: PaymentOrder.fromJson(
        json['order'] as Map<String, dynamic>? ?? const {},
      ),
      subscription: json['subscription'] is Map<String, dynamic>
          ? WorkspaceSubscription.fromJson(
              json['subscription'] as Map<String, dynamic>,
            )
          : null,
      invoice: json['invoice'] is Map<String, dynamic>
          ? Invoice.fromJson(json['invoice'] as Map<String, dynamic>)
          : null,
    );
  }
}

String formatVnd(num value) {
  final raw = value.round().toString();
  final buffer = StringBuffer();
  for (var index = 0; index < raw.length; index++) {
    final reverseIndex = raw.length - index;
    buffer.write(raw[index]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write('.');
    }
  }
  return '${buffer.toString()}đ';
}
