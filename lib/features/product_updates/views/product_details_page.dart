import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../product_model.dart';
import '../product_provider.dart';

class ProductDetailsPage extends ConsumerStatefulWidget {
  final ProductModel product;

  const ProductDetailsPage({super.key, required this.product});

  @override
  ConsumerState<ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends ConsumerState<ProductDetailsPage> {
  static const List<String> _allPlatforms = [
    'Windows',
    'Web',
    'Android',
    'iOS',
    'macOS',
    'Linux',
  ];

  static const List<String> _licenseTypes = [
    'One-Time + Monthly',
    'Subscription',
    'One-Time / Lifetime',
    'Per-Branch',
    'Free / Internal',
  ];

  static const List<String> _softwareStatuses = [
    'Active',
    'Beta',
    'Maintenance',
    'Inactive',
  ];

  static const List<String> _hardwareStatuses = [
    'Active',
    'Out of Stock',
    'Pre-Order',
    'Inactive',
  ];

  static const String _addNewTypeSentinel = '__add_new_hardware_type__';

  static const List<String> _conditions = [
    'Brand New',
    'Refurbished',
    'Used',
  ];

  late String _selectedCategory; // 'Software' or 'Hardware'
  late String _selectedStatus;

  // Common controllers
  late TextEditingController _nameController;
  late TextEditingController _priceController;
  late TextEditingController _descController;
  late TextEditingController _featuresController;
  late TextEditingController _imageController;
  late bool _showOnWebsite;
  late bool _featured;

  // Software controllers
  late TextEditingController _versionController;
  late TextEditingController _monthlyFeeController;
  late TextEditingController _maxSlotsController;
  late TextEditingController _downloadUrlController;
  late TextEditingController _changelogController;
  late Set<String> _selectedPlatforms;
  late String _selectedLicenseType;

  // Hardware controllers
  late TextEditingController _brandController;
  late TextEditingController _modelNumberController;
  late TextEditingController _skuController;
  late TextEditingController _stockQtyController;
  late TextEditingController _warrantyController;
  late TextEditingController _specsController;
  late String _selectedSubCategory;
  late String _selectedCondition;
  late List<ProductVariant> _variants;

  bool _saving = false;

  bool get _isSoftware => _selectedCategory == 'Software';

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _selectedCategory = p.isSoftware ? 'Software' : 'Hardware';

    final validStatuses = _isSoftware ? _softwareStatuses : _hardwareStatuses;
    _selectedStatus = validStatuses.contains(p.status) ? p.status : 'Active';

    _nameController = TextEditingController(text: p.name);
    _priceController = TextEditingController(
      text: p.price > 0 ? p.price.toStringAsFixed(0) : '',
    );
    _descController = TextEditingController(text: p.description);
    _featuresController = TextEditingController(text: p.features.join('\n'));
    _imageController = TextEditingController(text: p.imageUrl);
    _showOnWebsite = p.showOnWebsite;
    _featured = p.featured;

    // Software
    _versionController = TextEditingController(text: p.version);
    _monthlyFeeController = TextEditingController(
      text: p.monthlyFee > 0 ? p.monthlyFee.toStringAsFixed(0) : '0',
    );
    _maxSlotsController = TextEditingController(
      text: (p.maxSlots != null && p.maxSlots! > 0) ? p.maxSlots.toString() : '',
    );
    _downloadUrlController = TextEditingController(text: p.downloadUrl);
    _changelogController = TextEditingController(text: p.changelog);
    _selectedPlatforms = Set<String>.from(p.platforms);
    _selectedLicenseType = _licenseTypes.contains(p.licenseType)
        ? p.licenseType
        : _licenseTypes.first;

    // Hardware
    _brandController = TextEditingController(text: p.brand);
    _modelNumberController = TextEditingController(text: p.modelNumber);
    _skuController = TextEditingController(text: p.sku);
    _stockQtyController = TextEditingController(text: p.stockQty.toString());
    _warrantyController = TextEditingController(text: p.warranty);
    _specsController = TextEditingController(text: p.specs);
    _selectedSubCategory = p.subCategory.trim().isNotEmpty
        ? p.subCategory.trim()
        : defaultHardwareTypes.first;
    _selectedCondition = _conditions.contains(p.condition)
        ? p.condition
        : 'Brand New';
    _variants = List<ProductVariant>.from(p.variants);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _descController.dispose();
    _featuresController.dispose();
    _imageController.dispose();
    _versionController.dispose();
    _monthlyFeeController.dispose();
    _maxSlotsController.dispose();
    _downloadUrlController.dispose();
    _changelogController.dispose();
    _brandController.dispose();
    _modelNumberController.dispose();
    _skuController.dispose();
    _stockQtyController.dispose();
    _warrantyController.dispose();
    _specsController.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Colors.white70),
      hintStyle: const TextStyle(color: Colors.white30),
      enabledBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Colors.white24),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(
          color: _isSoftware ? const Color(0xFF6C63FF) : const Color(0xFF00BFA6),
        ),
      ),
    );
  }

  Future<void> _addCustomHardwareType() async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF252538),
        title: const Text('Add Hardware Type', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: _fieldDecoration(
            'Hardware Type Name *',
            hint: 'e.g. Label Printer, Weighing Scale',
          ),
          onSubmitted: (_) {
            final v = ctrl.text.trim();
            if (v.isNotEmpty) Navigator.pop(ctx, v);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00BFA6)),
            onPressed: () {
              final v = ctrl.text.trim();
              if (v.isNotEmpty) Navigator.pop(ctx, v);
            },
            child: const Text('Add Type', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (created == null || created.trim().isEmpty) return;
    try {
      final saved =
          await ref.read(productControllerProvider).addHardwareType(created);
      if (mounted) {
        setState(() => _selectedSubCategory = saved);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save hardware type: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _addVariantDialog() async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();

    final result = await showDialog<ProductVariant>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF252538),
        title: const Text('Add Hardware Variant', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: _fieldDecoration('Variant Name', hint: 'e.g. USB + Bluetooth'),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: _fieldDecoration('Price (LKR)', hint: 'e.g. 16500'),
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00BFA6)),
            onPressed: () {
              final n = nameCtrl.text.trim();
              final p = double.tryParse(priceCtrl.text.trim()) ?? 0.0;
              if (n.isNotEmpty) {
                Navigator.pop(ctx, ProductVariant(name: n, price: p));
              }
            },
            child: const Text('Add', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (result != null) {
      setState(() => _variants.add(result));
    }
  }

  Future<void> _saveChanges() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product name is required.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final parsedFeatures = _featuresController.text
          .split(RegExp(r'[\n,]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final updatedData = <String, dynamic>{
        'name': _nameController.text.trim(),
        'category': _selectedCategory,
        'status': _selectedStatus,
        'price': double.tryParse(_priceController.text.trim()) ?? 0.0,
        'description': _descController.text.trim(),
        'features': parsedFeatures,
        'image_url': _imageController.text.trim(),
        'showOnWebsite': _showOnWebsite,
        'featured': _featured,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };

      if (_isSoftware) {
        final parsedSlots = int.tryParse(_maxSlotsController.text.trim());
        updatedData.addAll({
          'version': _versionController.text.trim(),
          'monthly_fee': double.tryParse(_monthlyFeeController.text.trim()) ?? 0.0,
          'maxSlots': (parsedSlots != null && parsedSlots > 0) ? parsedSlots : null,
          'platforms': _selectedPlatforms.toList(),
          'licenseType': _selectedLicenseType,
          'downloadUrl': _downloadUrlController.text.trim(),
          'changelog': _changelogController.text.trim(),
        });
      } else {
        final stockQty = int.tryParse(_stockQtyController.text.trim()) ?? 0;
        updatedData.addAll({
          'brand': _brandController.text.trim(),
          'modelNumber': _modelNumberController.text.trim(),
          'sku': _skuController.text.trim(),
          'subCategory': _selectedSubCategory,
          'stock': stockQty,
          'stockQty': stockQty,
          'warranty': _warrantyController.text.trim(),
          'specs': _specsController.text.trim(),
          'condition': _selectedCondition,
          'variants': _variants.map((v) => v.toJson()).toList(),
        });
      }

      await ref
          .read(productControllerProvider)
          .updateProduct(widget.product.id, updatedData);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_isSoftware ? 'Software' : 'Hardware'} product updated successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update failed: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _deleteProduct() {
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF252538),
          title: const Text('Delete Product', style: TextStyle(color: Colors.white)),
          content: Text(
            'Are you sure you want to delete "${widget.product.name}"?',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await ref
                      .read(productControllerProvider)
                      .deleteProduct(widget.product.id);
                  if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  if (mounted) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Product deleted and synced.'),
                        backgroundColor: Colors.green,
                      ),
                    );
                    Navigator.pop(context);
                  }
                } catch (e) {
                  if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  if (mounted) {
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text('Delete failed: $e'),
                        backgroundColor: Colors.redAccent,
                      ),
                    );
                  }
                }
              },
              child: const Text('Delete', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = _isSoftware ? const Color(0xFF6C63FF) : const Color(0xFF00BFA6);
    final statuses = _isSoftware ? _softwareStatuses : _hardwareStatuses;
    final liveHardwareTypes = List<String>.from(
      ref.watch(hardwareTypesStreamProvider).valueOrNull ?? defaultHardwareTypes,
    );
    if (_selectedSubCategory.isNotEmpty &&
        !liveHardwareTypes.contains(_selectedSubCategory)) {
      liveHardwareTypes.insert(0, _selectedSubCategory);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF1E1E2C),
      appBar: AppBar(
        title: Row(
          children: [
            Icon(_isSoftware ? Icons.apps_rounded : Icons.devices_other_rounded, color: accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${widget.product.name} (${_isSoftware ? 'Software' : 'Hardware'})',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF252538),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.redAccent),
            onPressed: _deleteProduct,
            tooltip: 'Delete Product',
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Container(
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: const Color(0xFF252538),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedCategory,
                          dropdownColor: const Color(0xFF252538),
                          decoration: _fieldDecoration('Product Division'),
                          style: const TextStyle(color: Colors.white),
                          items: const [
                            DropdownMenuItem(value: 'Software', child: Text('Software')),
                            DropdownMenuItem(value: 'Hardware', child: Text('Hardware')),
                          ],
                          onChanged: (val) {
                            if (val != null && val != _selectedCategory) {
                              setState(() {
                                _selectedCategory = val;
                                final list = _isSoftware ? _softwareStatuses : _hardwareStatuses;
                                if (!list.contains(_selectedStatus)) {
                                  _selectedStatus = 'Active';
                                }
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: statuses.contains(_selectedStatus) ? _selectedStatus : statuses.first,
                          dropdownColor: const Color(0xFF252538),
                          decoration: _fieldDecoration('Status'),
                          style: const TextStyle(color: Colors.white),
                          items: statuses
                              .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedStatus = val);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _nameController,
                    decoration: _fieldDecoration(
                      _isSoftware ? 'Software Name' : 'Hardware Product Name',
                    ),
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 16),

                  if (_isSoftware) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _versionController,
                            decoration: _fieldDecoration('Current Version', hint: 'e.g. v2.1.0'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _selectedLicenseType,
                            dropdownColor: const Color(0xFF252538),
                            decoration: _fieldDecoration('License Model'),
                            style: const TextStyle(color: Colors.white),
                            items: _licenseTypes
                                .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedLicenseType = val);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _priceController,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDecoration('Setup / Base Price (LKR)'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: _monthlyFeeController,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDecoration('Monthly Subscription (LKR)'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: _maxSlotsController,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDecoration(
                              'Package Quantity / Slots (Optional)',
                              hint: 'Leave empty for Unlimited',
                            ),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Supported Platforms',
                      style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _allPlatforms.map((platform) {
                        final selected = _selectedPlatforms.contains(platform);
                        return FilterChip(
                          label: Text(platform),
                          selected: selected,
                          selectedColor: accent.withValues(alpha: 0.25),
                          checkmarkColor: Colors.white,
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : Colors.white70,
                          ),
                          backgroundColor: Colors.white.withValues(alpha: 0.06),
                          onSelected: (val) {
                            setState(() {
                              if (val) {
                                _selectedPlatforms.add(platform);
                              } else {
                                _selectedPlatforms.remove(platform);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _downloadUrlController,
                      decoration: _fieldDecoration('Download / Portal URL', hint: 'https://...'),
                      style: const TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _changelogController,
                      maxLines: 3,
                      decoration: _fieldDecoration('Release Notes / Changelog'),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: liveHardwareTypes.contains(_selectedSubCategory)
                                ? _selectedSubCategory
                                : liveHardwareTypes.first,
                            dropdownColor: const Color(0xFF252538),
                            decoration: _fieldDecoration('Hardware Type'),
                            style: const TextStyle(color: Colors.white),
                            items: [
                              ...liveHardwareTypes.map(
                                (t) => DropdownMenuItem(value: t, child: Text(t)),
                              ),
                              DropdownMenuItem(
                                value: _addNewTypeSentinel,
                                child: Row(
                                  children: [
                                    Icon(Icons.add_circle_outline, color: accent, size: 18),
                                    const SizedBox(width: 8),
                                    Text(
                                      '+ Add New Type...',
                                      style: TextStyle(
                                        color: accent,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              if (val == null) return;
                              if (val == _addNewTypeSentinel) {
                                _addCustomHardwareType();
                              } else {
                                setState(() => _selectedSubCategory = val);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _addCustomHardwareType,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('New Type'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: accent,
                            side: BorderSide(color: accent),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _selectedCondition,
                            dropdownColor: const Color(0xFF252538),
                            decoration: _fieldDecoration('Condition'),
                            style: const TextStyle(color: Colors.white),
                            items: _conditions
                                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedCondition = val);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _brandController,
                            decoration: _fieldDecoration('Brand', hint: 'e.g. Xprinter, Sunmi'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: _modelNumberController,
                            decoration: _fieldDecoration('Model Number', hint: 'e.g. XP-80C'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: _skuController,
                            decoration: _fieldDecoration('SKU / Code'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _priceController,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDecoration('Selling Price (LKR)'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: _stockQtyController,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDecoration('Stock Quantity'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: _warrantyController,
                            decoration: _fieldDecoration('Warranty', hint: 'e.g. 1 Year'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _specsController,
                      maxLines: 3,
                      decoration: _fieldDecoration(
                        'Technical Specifications',
                        hint: 'e.g. 80mm thermal, auto-cutter, USB + LAN',
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Hardware Variants',
                          style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                        ),
                        TextButton.icon(
                          onPressed: _addVariantDialog,
                          icon: Icon(Icons.add, color: accent, size: 18),
                          label: Text('Add Variant', style: TextStyle(color: accent)),
                        ),
                      ],
                    ),
                    if (_variants.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _variants.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final v = entry.value;
                          return Chip(
                            backgroundColor: Colors.white.withValues(alpha: 0.08),
                            label: Text(
                              '${v.name} — LKR ${v.price.toStringAsFixed(0)}',
                              style: const TextStyle(color: Colors.white),
                            ),
                            deleteIcon: const Icon(Icons.close, size: 16, color: Colors.white70),
                            onDeleted: () => setState(() => _variants.removeAt(idx)),
                          );
                        }).toList(),
                      ),
                  ],

                  const SizedBox(height: 16),
                  TextField(
                    controller: _descController,
                    maxLines: 3,
                    decoration: _fieldDecoration('Description'),
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _featuresController,
                    maxLines: 3,
                    decoration: _fieldDecoration(
                      'Key Features (one per line or comma-separated)',
                      hint: 'Cloud Backup\nOffline POS Mode\nMulti-Branch Sync',
                    ),
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _imageController,
                    decoration: _fieldDecoration('Image URL'),
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text(
                            'Show on AuraAxon Website',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Publishes to pos-system-1-49ec7 / products',
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                          activeThumbColor: accent,
                          value: _showOnWebsite,
                          onChanged: (val) => setState(() => _showOnWebsite = val),
                        ),
                        const Divider(height: 1, color: Colors.white10),
                        SwitchListTile(
                          title: const Text(
                            'Featured Product',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Pin as featured item on AuraAxon Website',
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                          activeThumbColor: Colors.amberAccent,
                          value: _featured,
                          onChanged: (val) => setState(() => _featured = val),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _saveChanges,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _saving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text(
                              'Save Changes',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
