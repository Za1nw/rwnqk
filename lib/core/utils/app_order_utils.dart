import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';

class AppOrderUtils {
  AppOrderUtils._();

  static const List<String> _progressOrder = [
    'pending_coordination',
    'order_placed',
    'confirmed',
    'processing',
    'collecting',
    'in_transit_to_hub',
    'packed',
    'shipped',
    'delivered',
  ];

  static String normalizeStatus(String status) {
    final s = status.trim().toLowerCase();
    if (s == 'canceled') return 'cancelled';
    if (s == 'pending') return 'order_placed';
    return s;
  }

  /// Maps detailed backend order statuses into the 4 customer-facing tracking stages.
  static String customerTrackingStageKey(String status) {
    switch (normalizeStatus(status)) {
      case 'pending_coordination':
      case 'order_placed':
        return 'order_placed';
      case 'confirmed':
      case 'processing':
      case 'collecting':
      case 'in_transit_to_hub':
      case 'packed':
        return 'processing';
      case 'shipped':
        return 'shipped';
      case 'partially_delivered':
      case 'delivered':
        return 'delivered';
      case 'cancelled':
        return 'cancelled';
      case 'partially_returned':
      case 'returned':
        return 'returned';
      default:
        return 'order_placed';
    }
  }

  static bool isCancelled(String status) {
    final s = status.trim().toLowerCase();
    return s == 'cancelled' || s == 'canceled';
  }

  static String statusLabel(String status) {
    switch (status.trim().toLowerCase()) {
      case 'pending_coordination':
        return Tk.ordersStatusPendingCoordination;
      case 'order_placed':
      case 'pending':
        return Tk.ordersStatusPending;
      case 'confirmed':
        return Tk.ordersStatusConfirmed;
      case 'processing':
      case 'collecting':
      case 'in_transit_to_hub':
        return Tk.ordersStatusProcessing;
      case 'packed':
        return Tk.ordersStatusPacked;
      case 'shipped':
        return Tk.ordersStatusShipped;
      case 'partially_delivered':
      case 'delivered':
        return Tk.ordersStatusDelivered;
      case 'cancelled':
      case 'canceled':
        return Tk.ordersStatusCanceled;
      case 'partially_returned':
      case 'returned':
        return Tk.ordersStatusReturned;
      default:
        return status;
    }
  }

  static String paymentStatusLabel(String status) {
    switch (status.trim().toLowerCase()) {
      case 'pending':
      case 'unpaid':
        return Tk.ordersPaymentStatusPending;
      case 'paid':
      case 'verified':
        return Tk.ordersPaymentStatusPaid;
      case 'failed':
      case 'rejected':
        return Tk.ordersPaymentStatusFailed;
      case 'refunded':
        return Tk.ordersPaymentStatusRefunded;
      case 'awaiting_review':
      case 'pending_review':
        return Tk.ordersPaymentStatusAwaitingReview;
      default:
        return status;
    }
  }

  static IconData statusIcon(String status, {bool trackingStyle = false}) {
    final s = status.trim().toLowerCase();
    if (trackingStyle) {
      switch (s) {
        case 'pending_coordination':
          return Icons.support_agent_rounded;
        case 'order_placed':
        case 'pending':
          return Icons.timelapse_rounded;
        case 'confirmed':
          return Icons.verified_rounded;
        case 'processing':
        case 'collecting':
        case 'in_transit_to_hub':
          return Icons.inventory_2_outlined;
        case 'packed':
          return Icons.inventory_rounded;
        case 'shipped':
          return Icons.local_shipping_rounded;
        case 'delivered':
          return Icons.check_circle_rounded;
        case 'cancelled':
        case 'canceled':
          return Icons.cancel_rounded;
        case 'returned':
          return Icons.assignment_return_rounded;
        default:
          return Icons.info_outline_rounded;
      }
    }

    switch (s) {
      case 'pending_coordination':
        return Icons.support_agent_rounded;
      case 'order_placed':
      case 'pending':
        return Icons.hourglass_top_rounded;
      case 'confirmed':
        return Icons.verified_rounded;
      case 'processing':
      case 'collecting':
      case 'in_transit_to_hub':
        return Icons.inventory_2_outlined;
      case 'packed':
        return Icons.inventory_rounded;
      case 'shipped':
        return Icons.local_shipping_rounded;
      case 'delivered':
        return Icons.check_circle_rounded;
      case 'cancelled':
      case 'canceled':
        return Icons.cancel_rounded;
      case 'returned':
        return Icons.assignment_return_rounded;
      default:
        return Icons.info_rounded;
    }
  }

  static Color statusColor(BuildContext context, String status) {
    final s = status.trim().toLowerCase();
    if (s == 'cancelled' || s == 'canceled' || s == 'returned' || s == 'partially_returned') {
      return context.destructive;
    }
    if (s == 'delivered' || s == 'partially_delivered') return context.success;
    if (s == 'shipped' || s == 'pending_coordination') return context.warning;
    return context.primary;
  }

  static String etaText(String status) {
    switch (status.trim().toLowerCase()) {
      case 'pending_coordination':
        return Tk.ordersEtaPendingCoordination;
      case 'order_placed':
      case 'pending':
        return Tk.ordersEtaPending;
      case 'confirmed':
      case 'processing':
      case 'packed':
        return Tk.ordersEtaConfirmed;
      case 'shipped':
        return Tk.ordersEtaShipped;
      case 'delivered':
        return Tk.ordersEtaDelivered;
      case 'cancelled':
      case 'canceled':
        return Tk.ordersEtaCanceled;
      case 'returned':
        return Tk.ordersEtaReturned;
      default:
        return Tk.ordersEtaPending;
    }
  }

  static bool canCancel(String status) {
    final s = status.trim().toLowerCase();
    return s == 'pending_coordination' ||
        s == 'order_placed' ||
        s == 'confirmed' ||
        s == 'processing' ||
        s == 'collecting' ||
        s == 'pending';
  }

  static bool canReorder(String status) {
    final s = status.trim().toLowerCase();
    return s == 'delivered' ||
        s == 'cancelled' ||
        s == 'canceled' ||
        s == 'returned';
  }

  static bool isStepDone({required String currentStatus, required String key}) {
    final cur = normalizeStatus(currentStatus);
    final k = normalizeStatus(key);

    if (cur == 'cancelled' || cur == 'returned') {
      return k == 'order_placed' || k == cur;
    }

    final currentIndex = _progressOrder.indexOf(cur);
    final keyIndex = _progressOrder.indexOf(k);

    if (currentIndex == -1 || keyIndex == -1) {
      return k == cur;
    }

    return keyIndex <= currentIndex;
  }

  static bool isCompleted(String status) {
    return status.trim().toLowerCase() == 'delivered';
  }

  static bool isCanceled(String status) {
    return status == 'canceled';
  }

  static bool isActive(String status) {
    return !isCompleted(status) && !isCanceled(status);
  }
}
