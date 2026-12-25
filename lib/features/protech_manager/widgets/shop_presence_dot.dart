import 'dart:async';

import 'package:flutter/material.dart';

import '../utils/shop_presence.dart';

/// Live green/grey presence dot with automatic 5-minute expiration refresh
/// and descriptive tooltip (`"Online (windows)"`, `"Last seen ..."`, `"Offline"`).
class ShopPresenceDot extends StatefulWidget {
  final bool? isOnline;
  final DateTime? lastSeenAt;
  final String? onlinePlatform;
  final double size;

  const ShopPresenceDot({
    super.key,
    required this.isOnline,
    required this.lastSeenAt,
    this.onlinePlatform,
    this.size = 10,
  });

  @override
  State<ShopPresenceDot> createState() => _ShopPresenceDotState();
}

class _ShopPresenceDotState extends State<ShopPresenceDot> {
  static const Color _onlineColor = Color(0xFF22C55E);
  Timer? _expiryTimer;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant ShopPresenceDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isOnline != widget.isOnline ||
        oldWidget.lastSeenAt != widget.lastSeenAt) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    if (isShopOnline(widget.isOnline, widget.lastSeenAt)) {
      // Re-evaluate periodically so a crashed shop expires after 5 minutes
      // without requiring a new Firestore snapshot.
      _expiryTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (!mounted) return;
        setState(() {});
        if (!isShopOnline(widget.isOnline, widget.lastSeenAt)) {
          _expiryTimer?.cancel();
          _expiryTimer = null;
        }
      });
    }
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final online = isShopOnline(widget.isOnline, widget.lastSeenAt);
    final tooltip = formatPresenceTooltip(
      isOnline: widget.isOnline,
      lastSeenAt: widget.lastSeenAt,
      onlinePlatform: widget.onlinePlatform,
    );

    return Tooltip(
      message: tooltip,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: online ? _onlineColor : Colors.white30,
          boxShadow: online
              ? [
                  BoxShadow(
                    color: _onlineColor.withValues(alpha: 0.55),
                    blurRadius: 6,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}

/// Compact badge displaying how many shops are currently online.
class OnlineCountBadge extends StatelessWidget {
  final int onlineCount;
  final int? totalCount;

  const OnlineCountBadge({
    super.key,
    required this.onlineCount,
    this.totalCount,
  });

  static const Color _onlineColor = Color(0xFF22C55E);

  @override
  Widget build(BuildContext context) {
    final label = totalCount != null
        ? '$onlineCount / $totalCount Online'
        : '$onlineCount Online';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _onlineColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _onlineColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: _onlineColor,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF4ADE80),
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
