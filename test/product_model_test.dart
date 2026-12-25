import 'package:auraaxon_manager/features/product_updates/product_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProductModel schema & dual-sync compatibility', () {
    test('parses Software product with website publishing fields', () {
      final model = ProductModel.fromJson({
        'id': 'SW-PRD-100',
        'name': 'AuraAxon Cloud POS',
        'version': 'v2.4.0',
        'status': 'Active',
        'releaseDate': '2026-12-16',
        'updatedAt': '2026-12-16T06:30:00.000Z',
        'category': 'Software',
        'price': 45000,
        'monthly_fee': 2500,
        'description': 'Full POS & ERP suite',
        'image_url': 'https://example.com/pos.png',
        'showOnWebsite': true,
        'featured': true,
        'features': ['Offline Sync', 'Multi-Branch', 'Thermal Receipt'],
        'platforms': ['Windows', 'Web', 'Android'],
        'licenseType': 'One-Time + Monthly',
        'maxSlots': 5,
      });

      expect(model.isSoftware, isTrue);
      expect(model.isHardware, isFalse);
      expect(model.category, 'Software');
      expect(model.price, 45000.0);
      expect(model.monthlyFee, 2500.0);
      expect(model.showOnWebsite, isTrue);
      expect(model.featured, isTrue);
      expect(model.features, ['Offline Sync', 'Multi-Branch', 'Thermal Receipt']);
      expect(model.maxSlots, 5);

      final json = model.toJson();
      expect(json['category'], 'Software');
      expect(json['showOnWebsite'], isTrue);
      expect(json['featured'], isTrue);
      expect(json['features'], ['Offline Sync', 'Multi-Branch', 'Thermal Receipt']);
      expect(json['updatedAt'], '2026-12-16T06:30:00.000Z');
    });

    test('parses Hardware product with stock and stockQty parity', () {
      final model = ProductModel.fromJson({
        'id': 'HW-PRD-200',
        'name': 'Xprinter XP-80C',
        'status': 'Active',
        'releaseDate': '2026-12-16',
        'category': 'Hardware',
        'price': 18500,
        'description': '80mm thermal receipt printer',
        'imageUrl': 'https://example.com/printer.png',
        'showOnWebsite': false,
        'stock': 14,
        'sku': 'XP-80C-USB',
        'brand': 'Xprinter',
        'modelNumber': 'XP-80C',
        'subCategory': 'Thermal Printer',
        'warranty': '1 Year',
        'condition': 'Brand New',
        'variants': [
          {'name': 'USB + LAN', 'price': 21000},
        ],
      });

      expect(model.isHardware, isTrue);
      expect(model.category, 'Hardware');
      expect(model.imageUrl, 'https://example.com/printer.png');
      expect(model.showOnWebsite, isFalse);
      expect(model.featured, isFalse);
      expect(model.stock, 14);
      expect(model.stockQty, 14);
      expect(model.variants.length, 1);

      final json = model.toJson();
      expect(json['stock'], 14);
      expect(json['stockQty'], 14);
      expect(json['sku'], 'XP-80C-USB');
    });

    test('normalizes legacy Accessory category to Hardware with subCategory', () {
      final model = ProductModel.fromJson({
        'id': 'ACC-1',
        'name': '80mm Thermal Paper Roll',
        'category': 'Accessory',
        'price': 350,
      });

      expect(model.category, 'Hardware');
      expect(model.isHardware, isTrue);
      expect(model.subCategory, 'Accessory');
      expect(model.showOnWebsite, isTrue);
    });
  });
}
