import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../product_model.dart';
import '../product_provider.dart';
import 'product_details_page.dart';

class ProductsPage extends ConsumerStatefulWidget {
  const ProductsPage({super.key});

  @override
  ConsumerState<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends ConsumerState<ProductsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _softwareSearch = '';
  String _hardwareSearch = '';
  String _hardwareTypeFilter = 'All';

  static const Color _softwareAccent = Color(0xFF6C63FF);
  static const Color _hardwareAccent = Color(0xFF00BFA6);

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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<String> _parseFeatures(String raw) {
    return raw
        .split(RegExp(r'[\n,]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  String _formatLkr(double amount) {
    final rounded = amount.toStringAsFixed(0);
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    final formatted = rounded.replaceAllMapped(reg, (m) => '${m[1]},');
    return 'LKR $formatted';
  }

  Future<void> _confirmDeleteProduct(BuildContext context, ProductModel product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF252538),
        title: const Text('Delete Product', style: TextStyle(color: Colors.white)),
        content: Text(
          'Delete "${product.name}" from both AuraAxon Manager and AuraAxon Website?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(this.context);
    try {
      await ref.read(productControllerProvider).deleteProduct(product.id);
      messenger.showSnackBar(
        SnackBar(
          content: Text('"${product.name}" deleted & synced.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Delete failed: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _toggleWebsitePublish(ProductModel product, bool value) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(productControllerProvider).setWebsiteVisibility(product.id, value);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            value
                ? '"${product.name}" published to AuraAxon Website.'
                : '"${product.name}" hidden from AuraAxon Website.',
          ),
          backgroundColor: value ? Colors.green : Colors.orange,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to update visibility: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Widget _buildWebsiteVisibilityTile({
    required bool showOnWebsite,
    required bool featured,
    required Color accent,
    required ValueChanged<bool> onShowChanged,
    required ValueChanged<bool> onFeaturedChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          SwitchListTile(
            dense: true,
            title: const Text(
              'Show on AuraAxon Website',
              style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Syncs directly to pos-system-1-49ec7',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
            activeThumbColor: accent,
            value: showOnWebsite,
            onChanged: onShowChanged,
          ),
          const Divider(height: 1, color: Colors.white10),
          SwitchListTile(
            dense: true,
            title: const Text(
              'Featured Product',
              style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Highlight at top of catalog',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
            activeThumbColor: Colors.amberAccent,
            value: featured,
            onChanged: onFeaturedChanged,
          ),
        ],
      ),
    );
  }

  void _showAddSoftwareDialog(BuildContext context) {
    final nameController = TextEditingController();
    final versionController = TextEditingController(text: 'v1.0.0');
    final priceController = TextEditingController();
    final monthlyFeeController = TextEditingController();
    final maxSlotsController = TextEditingController();
    final downloadUrlController = TextEditingController();
    final descController = TextEditingController();
    final featuresController = TextEditingController();
    final imageController = TextEditingController();
    String selectedLicenseType = _licenseTypes.first;
    String selectedStatus = 'Active';
    bool showOnWebsite = true;
    bool featured = false;
    final Set<String> selectedPlatforms = {'Windows', 'Web'};

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF252538),
              title: const Row(
                children: [
                  Icon(Icons.apps_rounded, color: _softwareAccent),
                  SizedBox(width: 10),
                  Text('Add Software Product', style: TextStyle(color: Colors.white)),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(labelText: 'Software Name *'),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: versionController,
                              decoration: const InputDecoration(labelText: 'Version (e.g. v1.0.0) *'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedStatus,
                              dropdownColor: const Color(0xFF252538),
                              decoration: const InputDecoration(labelText: 'Release Status'),
                              style: const TextStyle(color: Colors.white),
                              items: const ['Active', 'Beta', 'Maintenance', 'Inactive']
                                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) setDialogState(() => selectedStatus = val);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: selectedLicenseType,
                        dropdownColor: const Color(0xFF252538),
                        decoration: const InputDecoration(labelText: 'License Model'),
                        style: const TextStyle(color: Colors.white),
                        items: _licenseTypes
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedLicenseType = val);
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: priceController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Setup / Base Price (LKR)'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: monthlyFeeController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Monthly Fee (LKR)'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: maxSlotsController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Package Quantity / Slots (Optional)',
                          hintText: 'Leave empty for Unlimited',
                          hintStyle: TextStyle(color: Colors.white30, fontSize: 12),
                        ),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Supported Platforms:',
                        style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _allPlatforms.map((platform) {
                          final isSelected = selectedPlatforms.contains(platform);
                          return FilterChip(
                            label: Text(platform, style: const TextStyle(fontSize: 12)),
                            selected: isSelected,
                            selectedColor: _softwareAccent.withValues(alpha: 0.3),
                            checkmarkColor: Colors.white,
                            labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.white70),
                            backgroundColor: Colors.white.withValues(alpha: 0.06),
                            onSelected: (val) {
                              setDialogState(() {
                                if (val) {
                                  selectedPlatforms.add(platform);
                                } else {
                                  selectedPlatforms.remove(platform);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: downloadUrlController,
                        decoration: const InputDecoration(labelText: 'Download / Portal URL'),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descController,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'Description'),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: featuresController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Key Features (comma or newline separated)',
                          hintText: 'Cloud Sync, Offline Mode, Thermal Printing',
                          hintStyle: TextStyle(color: Colors.white30, fontSize: 12),
                        ),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: imageController,
                        decoration: const InputDecoration(labelText: 'Image / Icon URL'),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      _buildWebsiteVisibilityTile(
                        showOnWebsite: showOnWebsite,
                        featured: featured,
                        accent: _softwareAccent,
                        onShowChanged: (v) => setDialogState(() => showOnWebsite = v),
                        onFeaturedChanged: (v) => setDialogState(() => featured = v),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _softwareAccent),
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final version = versionController.text.trim();
                    final messenger = ScaffoldMessenger.of(this.context);
                    if (name.isEmpty) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Please enter the software name.'),
                          backgroundColor: Colors.redAccent,
                        ),
                      );
                      return;
                    }

                    final parsedSlots = int.tryParse(maxSlotsController.text.trim());
                    try {
                      await ref.read(productControllerProvider).addProduct(
                            name: name,
                            version: version,
                            category: 'Software',
                            status: selectedStatus,
                            price: double.tryParse(priceController.text.trim()) ?? 0.0,
                            monthlyFee: double.tryParse(monthlyFeeController.text.trim()) ?? 0.0,
                            maxSlots: (parsedSlots != null && parsedSlots > 0) ? parsedSlots : null,
                            description: descController.text.trim(),
                            imageUrl: imageController.text.trim(),
                            showOnWebsite: showOnWebsite,
                            featured: featured,
                            features: _parseFeatures(featuresController.text),
                            platforms: selectedPlatforms.toList(),
                            licenseType: selectedLicenseType,
                            downloadUrl: downloadUrlController.text.trim(),
                          );
                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text('Software "$name" added successfully.'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    } catch (e) {
                      messenger.showSnackBar(
                        SnackBar(content: Text('Failed to add software: $e'), backgroundColor: Colors.redAccent),
                      );
                    }
                  },
                  child: const Text('Save Software', style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  static const String _addNewTypeSentinel = '__add_new_hardware_type__';

  Future<String?> _showAddHardwareTypeDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF252538),
        title: const Row(
          children: [
            Icon(Icons.add_circle_outline, color: _hardwareAccent),
            SizedBox(width: 8),
            Text('Add Hardware Type', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            labelText: 'Hardware Type Name *',
            hintText: 'e.g. Label Printer, Weighing Scale, Card Reader',
            hintStyle: TextStyle(color: Colors.white30, fontSize: 12),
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
            style: ElevatedButton.styleFrom(backgroundColor: _hardwareAccent),
            onPressed: () {
              final v = ctrl.text.trim();
              if (v.isNotEmpty) Navigator.pop(ctx, v);
            },
            child: const Text('Add Type', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (created == null || created.trim().isEmpty) return null;
    try {
      return await ref.read(productControllerProvider).addHardwareType(created);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(this.context).showSnackBar(
          SnackBar(
            content: Text('Failed to save hardware type: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return null;
    }
  }

  void _showAddHardwareDialog(BuildContext context, List<String> initialTypes) {
    final nameController = TextEditingController();
    final brandController = TextEditingController();
    final modelController = TextEditingController();
    final skuController = TextEditingController();
    final priceController = TextEditingController();
    final stockController = TextEditingController(text: '10');
    final warrantyController = TextEditingController(text: '1 Year');
    final specsController = TextEditingController();
    final descController = TextEditingController();
    final featuresController = TextEditingController();
    final imageController = TextEditingController();
    final List<String> availableTypes = List<String>.from(
      initialTypes.isNotEmpty ? initialTypes : defaultHardwareTypes,
    );
    String selectedSubCategory = availableTypes.first;
    String selectedCondition = 'Brand New';
    String selectedStatus = 'Active';
    bool showOnWebsite = true;
    bool featured = false;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF252538),
              title: const Row(
                children: [
                  Icon(Icons.devices_other_rounded, color: _hardwareAccent),
                  SizedBox(width: 10),
                  Text('Add Hardware Product', style: TextStyle(color: Colors.white)),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(labelText: 'Hardware Name *'),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: availableTypes.contains(selectedSubCategory)
                                  ? selectedSubCategory
                                  : availableTypes.first,
                              dropdownColor: const Color(0xFF252538),
                              decoration: const InputDecoration(labelText: 'Hardware Type'),
                              style: const TextStyle(color: Colors.white),
                              items: [
                                ...availableTypes.map(
                                  (t) => DropdownMenuItem(value: t, child: Text(t)),
                                ),
                                const DropdownMenuItem(
                                  value: _addNewTypeSentinel,
                                  child: Row(
                                    children: [
                                      Icon(Icons.add_circle_outline, color: _hardwareAccent, size: 18),
                                      SizedBox(width: 8),
                                      Text(
                                        '+ Add New Type...',
                                        style: TextStyle(
                                          color: _hardwareAccent,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              onChanged: (val) async {
                                if (val == null) return;
                                if (val == _addNewTypeSentinel) {
                                  final newType = await _showAddHardwareTypeDialog(context);
                                  if (newType != null && newType.isNotEmpty) {
                                    setDialogState(() {
                                      if (!availableTypes.any(
                                        (t) => t.toLowerCase() == newType.toLowerCase(),
                                      )) {
                                        final otherIdx = availableTypes.indexOf('Other');
                                        if (otherIdx != -1) {
                                          availableTypes.insert(otherIdx, newType);
                                        } else {
                                          availableTypes.add(newType);
                                        }
                                      }
                                      selectedSubCategory = availableTypes.firstWhere(
                                        (t) => t.toLowerCase() == newType.toLowerCase(),
                                        orElse: () => newType,
                                      );
                                    });
                                  }
                                } else {
                                  setDialogState(() => selectedSubCategory = val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final newType = await _showAddHardwareTypeDialog(context);
                              if (newType != null && newType.isNotEmpty) {
                                setDialogState(() {
                                  if (!availableTypes.any(
                                    (t) => t.toLowerCase() == newType.toLowerCase(),
                                  )) {
                                    final otherIdx = availableTypes.indexOf('Other');
                                    if (otherIdx != -1) {
                                      availableTypes.insert(otherIdx, newType);
                                    } else {
                                      availableTypes.add(newType);
                                    }
                                  }
                                  selectedSubCategory = availableTypes.firstWhere(
                                    (t) => t.toLowerCase() == newType.toLowerCase(),
                                    orElse: () => newType,
                                  );
                                });
                              }
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('New Type'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _hardwareAccent,
                              side: const BorderSide(color: _hardwareAccent),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedCondition,
                              dropdownColor: const Color(0xFF252538),
                              decoration: const InputDecoration(labelText: 'Condition'),
                              style: const TextStyle(color: Colors.white),
                              items: const ['Brand New', 'Refurbished', 'Used']
                                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) setDialogState(() => selectedCondition = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedStatus,
                              dropdownColor: const Color(0xFF252538),
                              decoration: const InputDecoration(labelText: 'Status'),
                              style: const TextStyle(color: Colors.white),
                              items: const ['Active', 'Out of Stock', 'Pre-Order', 'Inactive']
                                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) setDialogState(() => selectedStatus = val);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: brandController,
                              decoration: const InputDecoration(labelText: 'Brand (e.g. Xprinter)'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: modelController,
                              decoration: const InputDecoration(labelText: 'Model No.'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: priceController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Selling Price (LKR) *'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: stockController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Stock Qty'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: warrantyController,
                              decoration: const InputDecoration(labelText: 'Warranty (e.g. 1 Year)'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: skuController,
                              decoration: const InputDecoration(labelText: 'SKU / Code'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: specsController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Technical Specifications (e.g. 80mm, USB+LAN)',
                        ),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descController,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'Description'),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: featuresController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Key Features (comma or newline separated)',
                          hintText: '80mm Auto-Cutter, USB + LAN, High Speed 260mm/s',
                          hintStyle: TextStyle(color: Colors.white30, fontSize: 12),
                        ),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: imageController,
                        decoration: const InputDecoration(labelText: 'Image URL'),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      _buildWebsiteVisibilityTile(
                        showOnWebsite: showOnWebsite,
                        featured: featured,
                        accent: _hardwareAccent,
                        onShowChanged: (v) => setDialogState(() => showOnWebsite = v),
                        onFeaturedChanged: (v) => setDialogState(() => featured = v),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _hardwareAccent),
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final messenger = ScaffoldMessenger.of(this.context);
                    if (name.isEmpty) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Please enter the hardware product name.'),
                          backgroundColor: Colors.redAccent,
                        ),
                      );
                      return;
                    }

                    final stockQty = int.tryParse(stockController.text.trim()) ?? 0;
                    final effectiveStatus =
                        (stockQty <= 0 && selectedStatus == 'Active')
                            ? 'Out of Stock'
                            : selectedStatus;
                    try {
                      await ref.read(productControllerProvider).addProduct(
                            name: name,
                            category: 'Hardware',
                            status: effectiveStatus,
                            price: double.tryParse(priceController.text.trim()) ?? 0.0,
                            description: descController.text.trim(),
                            imageUrl: imageController.text.trim(),
                            showOnWebsite: showOnWebsite,
                            featured: featured,
                            features: _parseFeatures(featuresController.text),
                            brand: brandController.text.trim(),
                            modelNumber: modelController.text.trim(),
                            sku: skuController.text.trim(),
                            subCategory: selectedSubCategory,
                            stockQty: stockQty,
                            warranty: warrantyController.text.trim(),
                            specs: specsController.text.trim(),
                            condition: selectedCondition,
                          );
                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text('Hardware "$name" added successfully.'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    } catch (e) {
                      messenger.showSnackBar(
                        SnackBar(content: Text('Failed to add hardware: $e'), backgroundColor: Colors.redAccent),
                      );
                    }
                  },
                  child: const Text('Save Hardware', style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildStatusBadge(String status) {
    final lower = status.toLowerCase();
    Color color = Colors.orangeAccent;
    if (lower == 'active') {
      color = Colors.greenAccent;
    } else if (lower == 'beta') {
      color = Colors.lightBlueAccent;
    } else if (lower == 'out of stock' || lower == 'inactive') {
      color = Colors.redAccent;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        status,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildSoftwareTab(List<ProductModel> allSoftware) {
    final q = _softwareSearch.trim().toLowerCase();
    final filtered = q.isEmpty
        ? allSoftware
        : allSoftware.where((p) {
            return p.name.toLowerCase().contains(q) ||
                p.id.toLowerCase().contains(q) ||
                p.version.toLowerCase().contains(q) ||
                p.licenseType.toLowerCase().contains(q);
          }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _softwareSearch = v),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Search software by name, version, or license model...',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                    prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFF1E1E2C),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Chip(
                backgroundColor: _softwareAccent.withValues(alpha: 0.16),
                label: Text(
                  '${allSoftware.where((p) => p.status.toLowerCase() == 'active').length} Active / ${allSoftware.length} Total',
                  style: const TextStyle(color: Color(0xFFB3AEFF), fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12, height: 1),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.apps_rounded, size: 56, color: _softwareAccent.withValues(alpha: 0.4)),
                      const SizedBox(height: 12),
                      const Text('No software products found', style: TextStyle(color: Colors.white70, fontSize: 16)),
                      const SizedBox(height: 6),
                      const Text(
                        'Click "Add Software" to register a new software product',
                        style: TextStyle(color: Colors.white38, fontSize: 13),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    child: DataTable(
                      showCheckboxColumn: false,
                      headingTextStyle: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                      columns: const [
                        DataColumn(label: Text('Software')),
                        DataColumn(label: Text('Version')),
                        DataColumn(label: Text('License Model')),
                        DataColumn(label: Text('Platforms')),
                        DataColumn(label: Text('Setup Price')),
                        DataColumn(label: Text('Monthly Fee')),
                        DataColumn(label: Text('Qty / Slots')),
                        DataColumn(label: Text('Release Date')),
                        DataColumn(label: Text('Status')),
                        DataColumn(label: Text('Website')),
                        DataColumn(label: Text('Actions')),
                      ],
                      rows: filtered.map((product) {
                        return DataRow(
                          onSelectChanged: (_) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ProductDetailsPage(product: product),
                              ),
                            );
                          },
                          cells: [
                            DataCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (product.featured) ...[
                                        const Icon(Icons.star_rounded, color: Colors.amberAccent, size: 15),
                                        const SizedBox(width: 4),
                                      ],
                                      Text(product.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                  Text(product.id, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                                ],
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: _softwareAccent.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  product.version.isNotEmpty ? product.version : '—',
                                  style: const TextStyle(color: Color(0xFFB3AEFF), fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                            DataCell(Text(product.licenseType, style: const TextStyle(color: Colors.white70))),
                            DataCell(
                              product.platforms.isEmpty
                                  ? const Text('—', style: TextStyle(color: Colors.white38))
                                  : Wrap(
                                      spacing: 4,
                                      children: product.platforms.take(3).map((pl) {
                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.08),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(pl, style: const TextStyle(fontSize: 11, color: Colors.white70)),
                                        );
                                      }).toList(),
                                    ),
                            ),
                            DataCell(Text(_formatLkr(product.price))),
                            DataCell(Text(_formatLkr(product.monthlyFee))),
                            DataCell(
                              product.maxSlots != null && product.maxSlots! > 0
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.amberAccent.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.amberAccent.withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Text(
                                        '${product.maxSlots} slots',
                                        style: const TextStyle(
                                          color: Colors.amberAccent,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    )
                                  : const Text(
                                      'Unlimited',
                                      style: TextStyle(color: Colors.white38, fontSize: 12),
                                    ),
                            ),
                            DataCell(Text(product.releaseDate.isNotEmpty ? product.releaseDate : '—')),
                            DataCell(_buildStatusBadge(product.status)),
                            DataCell(
                              Switch(
                                value: product.showOnWebsite,
                                activeThumbColor: _softwareAccent,
                                onChanged: (val) => _toggleWebsitePublish(product, val),
                              ),
                            ),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.white70),
                                    tooltip: 'Edit Software',
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => ProductDetailsPage(product: product),
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                    tooltip: 'Delete Software',
                                    onPressed: () => _confirmDeleteProduct(context, product),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildHardwareTab(
    List<ProductModel> allHardware,
    List<String> hardwareTypes,
  ) {
    final filterOptions = ['All', ...hardwareTypes];
    final effectiveFilter = filterOptions.contains(_hardwareTypeFilter)
        ? _hardwareTypeFilter
        : 'All';
    final q = _hardwareSearch.trim().toLowerCase();
    final filtered = allHardware.where((p) {
      final matchesType = effectiveFilter == 'All' ||
          p.subCategory.toLowerCase() == effectiveFilter.toLowerCase() ||
          p.category.toLowerCase() == effectiveFilter.toLowerCase();
      if (!matchesType) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.brand.toLowerCase().contains(q) ||
          p.modelNumber.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q) ||
          p.specs.toLowerCase().contains(q);
    }).toList();

    final lowStockCount = allHardware.where((p) => p.stockQty > 0 && p.stockQty <= 5).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 320,
                child: TextField(
                  onChanged: (v) => setState(() => _hardwareSearch = v),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Search hardware, brand, model, SKU...',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                    prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFF1E1E2C),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              DropdownButton<String>(
                value: effectiveFilter,
                dropdownColor: const Color(0xFF252538),
                style: const TextStyle(color: Colors.white, fontSize: 13),
                underline: Container(height: 1, color: Colors.white24),
                items: filterOptions
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _hardwareTypeFilter = val);
                },
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final added = await _showAddHardwareTypeDialog(context);
                  if (added != null && added.isNotEmpty && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Hardware type "$added" added!'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Type'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _hardwareAccent,
                  side: const BorderSide(color: _hardwareAccent),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
              ),
              Chip(
                backgroundColor: _hardwareAccent.withValues(alpha: 0.16),
                label: Text(
                  '${allHardware.length} Items${lowStockCount > 0 ? ' • $lowStockCount Low Stock' : ''}',
                  style: const TextStyle(color: Color(0xFF64FFDA), fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12, height: 1),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.devices_other_rounded, size: 56, color: _hardwareAccent.withValues(alpha: 0.4)),
                      const SizedBox(height: 12),
                      const Text('No hardware products found', style: TextStyle(color: Colors.white70, fontSize: 16)),
                      const SizedBox(height: 6),
                      const Text(
                        'Click "Add Hardware" to add POS devices, printers, scanners, or accessories',
                        style: TextStyle(color: Colors.white38, fontSize: 13),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    child: DataTable(
                      showCheckboxColumn: false,
                      headingTextStyle: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                      columns: const [
                        DataColumn(label: Text('Hardware Item')),
                        DataColumn(label: Text('Type')),
                        DataColumn(label: Text('Brand / Model')),
                        DataColumn(label: Text('Condition')),
                        DataColumn(label: Text('Price')),
                        DataColumn(label: Text('Stock')),
                        DataColumn(label: Text('Warranty')),
                        DataColumn(label: Text('Status')),
                        DataColumn(label: Text('Website')),
                        DataColumn(label: Text('Actions')),
                      ],
                      rows: filtered.map((product) {
                        final stockColor = product.stockQty <= 0
                            ? Colors.redAccent
                            : (product.stockQty <= 5 ? Colors.orangeAccent : Colors.greenAccent);
                        final brandModel = [
                          if (product.brand.isNotEmpty) product.brand,
                          if (product.modelNumber.isNotEmpty) product.modelNumber,
                        ].join(' • ');

                        return DataRow(
                          onSelectChanged: (_) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ProductDetailsPage(product: product),
                              ),
                            );
                          },
                          cells: [
                            DataCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (product.featured) ...[
                                        const Icon(Icons.star_rounded, color: Colors.amberAccent, size: 15),
                                        const SizedBox(width: 4),
                                      ],
                                      Text(product.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                  Text(
                                    product.sku.isNotEmpty ? 'SKU: ${product.sku}' : product.id,
                                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            DataCell(
                              Text(
                                product.subCategory.isNotEmpty ? product.subCategory : product.category,
                                style: const TextStyle(color: Colors.white70),
                              ),
                            ),
                            DataCell(Text(brandModel.isNotEmpty ? brandModel : '—')),
                            DataCell(Text(product.condition, style: const TextStyle(color: Colors.white70))),
                            DataCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(_formatLkr(product.price)),
                                  if (product.variants.isNotEmpty)
                                    Text(
                                      '${product.variants.length} variant(s)',
                                      style: const TextStyle(color: Color(0xFF64FFDA), fontSize: 11),
                                    ),
                                ],
                              ),
                            ),
                            DataCell(
                              Text(
                                '${product.stockQty}',
                                style: TextStyle(color: stockColor, fontWeight: FontWeight.bold),
                              ),
                            ),
                            DataCell(Text(product.warranty.isNotEmpty ? product.warranty : '—')),
                            DataCell(_buildStatusBadge(product.status)),
                            DataCell(
                              Switch(
                                value: product.showOnWebsite,
                                activeThumbColor: _hardwareAccent,
                                onChanged: (val) => _toggleWebsitePublish(product, val),
                              ),
                            ),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.white70),
                                    tooltip: 'Edit Hardware',
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => ProductDetailsPage(product: product),
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                    tooltip: 'Delete Hardware',
                                    onPressed: () => _confirmDeleteProduct(context, product),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productStreamProvider);
    final hardwareTypes =
        ref.watch(hardwareTypesStreamProvider).valueOrNull ?? defaultHardwareTypes;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 700;
    final isSoftwareTab = _tabController.index == 0;

    return Padding(
      padding: EdgeInsets.all(isMobile ? 16.0 : 32.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMobile) ...[
            const Text(
              'Products Management',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              'Separate catalog for Software releases and Hardware inventory.',
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _showAddSoftwareDialog(context),
                  icon: const Icon(Icons.apps_rounded, size: 18),
                  label: const Text('Add Software'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _softwareAccent,
                    foregroundColor: Colors.white,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _showAddHardwareDialog(context, hardwareTypes),
                  icon: const Icon(Icons.devices_other_rounded, size: 18),
                  label: const Text('Add Hardware'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _hardwareAccent,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Products Management',
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Manage Software releases & licensing separately from Hardware inventory & specs.',
                      style: TextStyle(color: Colors.white60),
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Sync pos-system-1-49ec7 ↔ auraaxon-manager',
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          final res = await ref
                              .read(productControllerProvider)
                              .syncCatalogBetweenProjects();
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                'Catalog synced (to Website DB: ${res.pushedToPos}, to Manager DB: ${res.pulledToManager}).',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } catch (e) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('Sync failed: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.sync_rounded, color: Colors.white70),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton.icon(
                      onPressed: () => isSoftwareTab
                          ? _showAddHardwareDialog(context, hardwareTypes)
                          : _showAddSoftwareDialog(context),
                      icon: Icon(
                        isSoftwareTab ? Icons.devices_other_rounded : Icons.apps_rounded,
                        size: 18,
                      ),
                      label: Text(isSoftwareTab ? 'Add Hardware' : 'Add Software'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: () => isSoftwareTab
                          ? _showAddSoftwareDialog(context)
                          : _showAddHardwareDialog(context, hardwareTypes),
                      icon: const Icon(Icons.add),
                      label: Text(isSoftwareTab ? 'Add Software' : 'Add Hardware'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSoftwareTab ? _softwareAccent : _hardwareAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          productsAsync.when(
            data: (products) {
              final softwareList = products.where((p) => p.isSoftware).toList();
              final hardwareList = products.where((p) => p.isHardware).toList();

              return Expanded(
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF252538),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicatorColor: isSoftwareTab ? _softwareAccent : _hardwareAccent,
                        indicatorWeight: 3,
                        labelColor: Colors.white,
                        unselectedLabelColor: Colors.white54,
                        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        tabs: [
                          Tab(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.apps_rounded, size: 18),
                                const SizedBox(width: 8),
                                Text('Software (${softwareList.length})'),
                              ],
                            ),
                          ),
                          Tab(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.devices_other_rounded, size: 18),
                                const SizedBox(width: 8),
                                Text('Hardware (${hardwareList.length})'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFF252538),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildSoftwareTab(softwareList),
                            _buildHardwareTab(hardwareList, hardwareTypes),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
            loading: () => const Expanded(child: Center(child: CircularProgressIndicator())),
            error: (error, stack) => Expanded(
              child: Center(
                child: Text('Error: $error', style: const TextStyle(color: Colors.red)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
