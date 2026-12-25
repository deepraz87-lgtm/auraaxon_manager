import '../../protech_manager/utils/shop_presence.dart';

class LicenseModel {
  final String id;
  final String customerName;
  final String productName;
  final bool isActive;
  final bool isOnline;
  final DateTime? lastSeenAt;
  final String? onlinePlatform;
  final String? appVersion;

  LicenseModel({
    required this.id,
    required this.customerName,
    required this.productName,
    required this.isActive,
    this.isOnline = false,
    this.lastSeenAt,
    this.onlinePlatform,
    this.appVersion,
  });

  bool get isCurrentlyOnline => isShopOnline(isOnline, lastSeenAt);

  // State යාවත්කාලීන කිරීම සඳහා copyWith ක්‍රමය (method)
  LicenseModel copyWith({
    String? id,
    String? customerName,
    String? productName,
    bool? isActive,
    bool? isOnline,
    DateTime? lastSeenAt,
    String? onlinePlatform,
    String? appVersion,
  }) {
    return LicenseModel(
      id: id ?? this.id,
      customerName: customerName ?? this.customerName,
      productName: productName ?? this.productName,
      isActive: isActive ?? this.isActive,
      isOnline: isOnline ?? this.isOnline,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      onlinePlatform: onlinePlatform ?? this.onlinePlatform,
      appVersion: appVersion ?? this.appVersion,
    );
  }
}
