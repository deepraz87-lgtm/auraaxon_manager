class ProductVariant {
  final String name;
  final double price;

  ProductVariant({required this.name, required this.price});

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    return ProductVariant(
      name: json['name']?.toString() ?? '',
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'price': price,
      };
}

class ProductModel {
  final String id;
  final String name;
  final String version;
  final String status;
  final String releaseDate;
  final String category; // 'Software' or 'Hardware' (legacy: 'Accessory', 'Bundle' treated as Hardware)
  final double price;
  final double monthlyFee;
  final String description;
  final String imageUrl;
  final bool showOnWebsite;
  final bool featured;
  final List<String> features;
  final String updatedAt;

  // Software-specific fields
  final List<String> platforms;
  final String licenseType;
  final String downloadUrl;
  final String changelog;
  final int? maxSlots; // null = Unlimited

  // Hardware-specific fields
  final String brand;
  final String modelNumber;
  final String sku;
  final String subCategory;
  final int stockQty;
  final String warranty;
  final String specs;
  final String condition;
  final List<ProductVariant> variants;

  int get stock => stockQty;
  bool get isSoftware => category.trim().toLowerCase() == 'software';
  bool get isHardware => !isSoftware;

  ProductModel({
    required this.id,
    required this.name,
    this.version = '',
    required this.status,
    required this.releaseDate,
    required this.category,
    required this.price,
    this.monthlyFee = 0.0,
    required this.description,
    required this.imageUrl,
    this.showOnWebsite = true,
    this.featured = false,
    this.features = const [],
    this.updatedAt = '',
    this.platforms = const [],
    this.licenseType = 'One-Time + Monthly',
    this.downloadUrl = '',
    this.changelog = '',
    this.maxSlots,
    this.brand = '',
    this.modelNumber = '',
    this.sku = '',
    this.subCategory = '',
    this.stockQty = 0,
    this.warranty = '',
    this.specs = '',
    this.condition = 'Brand New',
    this.variants = const [],
  });

  static bool _parseBool(dynamic value, {required bool defaultValue}) {
    if (value == null) return defaultValue;
    if (value is bool) return value;
    final str = value.toString().trim().toLowerCase();
    if (str == 'true' || str == '1' || str == 'yes') return true;
    if (str == 'false' || str == '0' || str == 'no') return false;
    return defaultValue;
  }

  static List<String> _parseStringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    List<ProductVariant> parsedVariants = [];
    if (json['variants'] != null && json['variants'] is List) {
      parsedVariants = (json['variants'] as List)
          .whereType<Map>()
          .map((v) => ProductVariant.fromJson(Map<String, dynamic>.from(v)))
          .toList();
    }

    final parsedPlatforms = _parseStringList(json['platforms']);
    final parsedFeatures = _parseStringList(json['features']);

    final rawCategory = json['category']?.toString().trim() ?? 'Hardware';
    final normalizedCategory =
        rawCategory.toLowerCase() == 'software' ? 'Software' : 'Hardware';
    final rawSubCategory =
        (json['subCategory'] ?? json['sub_category'])?.toString() ?? '';
    final inferredSubCategory = rawSubCategory.isNotEmpty
        ? rawSubCategory
        : (rawCategory == 'Accessory' || rawCategory == 'Bundle'
            ? rawCategory
            : '');

    final rawSlots = int.tryParse(
      (json['maxSlots'] ?? json['max_slots'] ?? json['packageQuantity'])
              ?.toString() ??
          '',
    );
    final parsedMaxSlots = (rawSlots != null && rawSlots > 0) ? rawSlots : null;

    final parsedStock = int.tryParse(
          (json['stock'] ?? json['stockQty'] ?? json['stock_qty'])
                  ?.toString() ??
              '0',
        ) ??
        0;

    return ProductModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unknown',
      version: json['version']?.toString() ?? '',
      status: json['status']?.toString() ?? 'Active',
      releaseDate:
          (json['releaseDate'] ?? json['release_date'])?.toString() ?? '',
      category: normalizedCategory,
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      monthlyFee: double.tryParse(
              (json['monthly_fee'] ?? json['monthlyFee'])?.toString() ?? '0') ??
          0.0,
      description: json['description']?.toString() ?? '',
      imageUrl: (json['image_url'] ?? json['imageUrl'])?.toString() ?? '',
      showOnWebsite: _parseBool(
        json['showOnWebsite'] ?? json['show_on_website'],
        defaultValue: true,
      ),
      featured: _parseBool(
        json['featured'] ?? json['isFeatured'],
        defaultValue: false,
      ),
      features: parsedFeatures,
      updatedAt: (json['updatedAt'] ?? json['updated_at'])?.toString() ?? '',
      platforms: parsedPlatforms,
      licenseType:
          (json['licenseType'] ?? json['license_type'])?.toString() ??
              'One-Time + Monthly',
      downloadUrl:
          (json['downloadUrl'] ?? json['download_url'])?.toString() ?? '',
      changelog: json['changelog']?.toString() ?? '',
      maxSlots: parsedMaxSlots,
      brand: json['brand']?.toString() ?? '',
      modelNumber:
          (json['modelNumber'] ?? json['model_number'])?.toString() ?? '',
      sku: json['sku']?.toString() ?? '',
      subCategory: inferredSubCategory,
      stockQty: parsedStock,
      warranty: json['warranty']?.toString() ?? '',
      specs: json['specs']?.toString() ?? '',
      condition: json['condition']?.toString() ?? 'Brand New',
      variants: parsedVariants,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'version': version,
        'status': status,
        'releaseDate': releaseDate,
        'updatedAt': updatedAt,
        'category': category,
        'price': price,
        'monthly_fee': monthlyFee,
        'description': description,
        'image_url': imageUrl,
        'showOnWebsite': showOnWebsite,
        'featured': featured,
        'features': features,
        'platforms': platforms,
        'licenseType': licenseType,
        'downloadUrl': downloadUrl,
        'changelog': changelog,
        'maxSlots': maxSlots,
        'brand': brand,
        'modelNumber': modelNumber,
        'sku': sku,
        'subCategory': subCategory,
        'stock': stockQty,
        'stockQty': stockQty,
        'warranty': warranty,
        'specs': specs,
        'condition': condition,
        'variants': variants.map((v) => v.toJson()).toList(),
      };
}
