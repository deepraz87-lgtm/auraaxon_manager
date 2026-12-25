import 'package:auraaxon_manager/features/protech_manager/services/shop_inspector_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ShopInspectorService helpers', () {
    test('isRowDeleted detects bool, numeric, and string deleted flags', () {
      expect(ShopInspectorService.isRowDeleted({'is_deleted': true}), isTrue);
      expect(ShopInspectorService.isRowDeleted({'is_deleted': 1}), isTrue);
      expect(ShopInspectorService.isRowDeleted({'is_deleted': 'true'}), isTrue);
      expect(ShopInspectorService.isRowDeleted({'is_deleted': '1'}), isTrue);

      expect(ShopInspectorService.isRowDeleted({'is_deleted': false}), isFalse);
      expect(ShopInspectorService.isRowDeleted({'is_deleted': 0}), isFalse);
      expect(ShopInspectorService.isRowDeleted({'is_deleted': null}), isFalse);
      expect(ShopInspectorService.isRowDeleted({}), isFalse);
    });

    test('parseSaleItems parses JSON string and raw list payloads safely', () {
      const jsonStr =
          '[{"product":{"name":"iPhone 13 Case","category":"Accessories","isRepair":false},"quantity":2,"unitPrice":1500.0,"selectedBarcodes":["BC-101"]}]';
      final parsed = ShopInspectorService.parseSaleItems(jsonStr);
      expect(parsed.length, 1);
      expect(parsed.first['quantity'], 2);
      expect(parsed.first['product']['name'], 'iPhone 13 Case');

      expect(ShopInspectorService.parseSaleItems(''), isEmpty);
      expect(ShopInspectorService.parseSaleItems('invalid-json'), isEmpty);
    });

    test('parseStringList parses JSON array string and plain string', () {
      expect(
        ShopInspectorService.parseStringList('["88882823","99991111"]'),
        ['88882823', '99991111'],
      );
      expect(ShopInspectorService.parseStringList('Cash'), ['Cash']);
      expect(ShopInspectorService.parseStringList(null), isEmpty);
    });
  });

  group('InspectedShopProfile status priority', () {
    test('treats isActive == true as active even when legacy status is pending', () {
      final shop = InspectedShopProfile.fromMap('kavindu_uid', {
        'businessName': 'Kavindu Mobile',
        'isActive': true,
        'status': 'pending',
      });
      expect(shop.status, 'active');
    });

    test('respects suspended, blocked, and rejected even when isActive is true', () {
      for (final restricted in ['suspended', 'BLOCKED', 'Rejected']) {
        final shop = InspectedShopProfile.fromMap('uid_$restricted', {
          'businessName': 'Restricted Shop',
          'isActive': true,
          'status': restricted,
        });
        expect(shop.status, restricted);
      }
    });

    test('falls back to rawStatus, inactive, or unknown when not active', () {
      expect(
        InspectedShopProfile.fromMap('s1', {
          'isActive': false,
          'status': 'pending',
        }).status,
        'pending',
      );
      expect(
        InspectedShopProfile.fromMap('s2', {'isActive': false}).status,
        'inactive',
      );
      expect(
        InspectedShopProfile.fromMap('s3', {}).status,
        'unknown',
      );
    });

    test('parses presence and sync/upload status fields from Firestore map', () {
      final now = DateTime.now();
      final shop = InspectedShopProfile.fromMap('s_online', {
        'businessName': 'Live Shop',
        'isActive': true,
        'isOnline': true,
        'lastSeenAt': Timestamp.fromDate(now),
        'onlinePlatform': 'windows',
        'lastFullSyncStatus': 'auto_daily: Sync already in progress.',
        'lastForceUploadAt': Timestamp.fromDate(now),
        'lastForceUploadStatus': 'Successfully forced upload of 120 items to Cloud!',
      });
      expect(shop.isOnline, isTrue);
      expect(shop.onlinePlatform, 'windows');
      expect(shop.lastSeenAt, isNotNull);
      expect(shop.lastFullSyncStatus, 'auto_daily: Sync already in progress.');
      expect(shop.lastForceUploadAt, isNotNull);
      expect(
        shop.lastForceUploadStatus,
        'Successfully forced upload of 120 items to Cloud!',
      );
      expect(
        isShopOnline(shop.isOnline, shop.lastSeenAt, now: now),
        isTrue,
      );
    });
  });

  group('isShopOnline 5-minute threshold', () {
    final now = DateTime(2026, 12, 22, 10, 45, 0);

    test('returns true when isOnline is true and lastSeenAt is within 5 minutes', () {
      expect(
        isShopOnline(true, now.subtract(const Duration(minutes: 2)), now: now),
        isTrue,
      );
      expect(
        isShopOnline(
          true,
          now.subtract(const Duration(minutes: 4, seconds: 59)),
          now: now,
        ),
        isTrue,
      );
    });

    test('returns false when lastSeenAt is 5 minutes or older', () {
      expect(
        isShopOnline(true, now.subtract(const Duration(minutes: 5)), now: now),
        isFalse,
      );
      expect(
        isShopOnline(true, now.subtract(const Duration(minutes: 12)), now: now),
        isFalse,
      );
    });

    test('returns false when isOnline is false/null or lastSeenAt is null', () {
      expect(
        isShopOnline(false, now.subtract(const Duration(minutes: 1)), now: now),
        isFalse,
      );
      expect(
        isShopOnline(null, now.subtract(const Duration(minutes: 1)), now: now),
        isFalse,
      );
      expect(isShopOnline(true, null, now: now), isFalse);
    });

    test('formatPresenceTooltip renders online platform and offline last seen', () {
      expect(
        formatPresenceTooltip(
          isOnline: true,
          lastSeenAt: now.subtract(const Duration(minutes: 1)),
          onlinePlatform: 'windows',
          now: now,
        ),
        'Online (windows)',
      );
      expect(
        formatPresenceTooltip(
          isOnline: false,
          lastSeenAt: now.subtract(const Duration(minutes: 8)),
          onlinePlatform: 'windows',
          now: now,
        ),
        'Last seen 8m ago',
      );
      expect(
        formatPresenceTooltip(
          isOnline: false,
          lastSeenAt: null,
          now: now,
        ),
        'Offline',
      );
    });
  });
}
