import 'package:auraaxon_manager/features/protech_manager/widgets/shop_presence_dot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ShopPresenceDot shows green dot and platform tooltip when online',
      (tester) async {
    final recent = DateTime.now().subtract(const Duration(minutes: 1));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShopPresenceDot(
            isOnline: true,
            lastSeenAt: recent,
            onlinePlatform: 'windows',
          ),
        ),
      ),
    );

    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tooltip.message, 'Online (windows)');

    final container = tester.widget<Container>(find.byType(Container));
    final decoration = container.decoration as BoxDecoration;
    expect(decoration.color, const Color(0xFF22C55E));
  });

  testWidgets('ShopPresenceDot shows grey dot and last seen tooltip when expired',
      (tester) async {
    final expired = DateTime.now().subtract(const Duration(minutes: 10));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShopPresenceDot(
            isOnline: true,
            lastSeenAt: expired,
            onlinePlatform: 'windows',
          ),
        ),
      ),
    );

    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tooltip.message, startsWith('Last seen '));

    final container = tester.widget<Container>(find.byType(Container));
    final decoration = container.decoration as BoxDecoration;
    expect(decoration.color, Colors.white30);
  });

  testWidgets('OnlineCountBadge renders online count text', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: OnlineCountBadge(onlineCount: 3, totalCount: 12),
        ),
      ),
    );

    expect(find.text('3 / 12 Online'), findsOneWidget);
  });
}
