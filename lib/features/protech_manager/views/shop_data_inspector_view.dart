import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/shop_inspector_service.dart';
import '../widgets/shop_presence_dot.dart';

class ShopDataInspectorView extends StatefulWidget {
  const ShopDataInspectorView({super.key});

  @override
  State<ShopDataInspectorView> createState() => _ShopDataInspectorViewState();
}

class _ShopDataInspectorViewState extends State<ShopDataInspectorView>
    with SingleTickerProviderStateMixin {
  static const Color _cardBg = Color(0xFF252538);
  static const Color _surfaceBg = Color(0xFF1E1E2C);
  static const Color _accent = Color(0xFF6C63FF);

  final ShopInspectorService _service = ShopInspectorService();
  late final TabController _subTabController;
  StreamSubscription<List<InspectedShopProfile>>? _shopsSub;
  Timer? _presenceTicker;

  bool _loadingShops = true;
  String? _shopsError;
  List<InspectedShopProfile> _shops = const [];
  InspectedShopProfile? _selectedShop;

  bool _loadingSnapshot = false;
  bool _sendingForceUpload = false;
  String? _snapshotError;
  ShopCloudSnapshot? _snapshot;

  final TextEditingController _salesSearchCtrl = TextEditingController();
  final TextEditingController _repairsSearchCtrl = TextEditingController();
  final TextEditingController _customersSearchCtrl = TextEditingController();
  final TextEditingController _productsSearchCtrl = TextEditingController();

  String _salesQuery = '';
  String _repairsQuery = '';
  String _customersQuery = '';
  String _productsQuery = '';

  @override
  void initState() {
    super.initState();
    _subTabController = TabController(length: 5, vsync: this);
    _shopsSub = _service.watchAllShops().listen(
      (shops) {
        if (!mounted) return;
        InspectedShopProfile? nextSelected = _selectedShop;
        if (nextSelected != null) {
          final match = shops.where((s) => s.shopId == nextSelected!.shopId);
          nextSelected = match.isNotEmpty ? match.first : nextSelected;
        }
        setState(() {
          _shops = shops;
          _selectedShop = nextSelected;
          _loadingShops = false;
          _shopsError = null;
        });
      },
      onError: (e) {
        if (!mounted) return;
        if (_shops.isEmpty) {
          setState(() {
            _shopsError = 'Failed to load shops from business_profiles: $e';
            _loadingShops = false;
          });
        }
      },
    );
    _presenceTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _shopsSub?.cancel();
    _presenceTicker?.cancel();
    _subTabController.dispose();
    _salesSearchCtrl.dispose();
    _repairsSearchCtrl.dispose();
    _customersSearchCtrl.dispose();
    _productsSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadShops({bool refreshSelectedSnapshot = false}) async {
    setState(() {
      _loadingShops = true;
      _shopsError = null;
    });

    try {
      final shops = await _service.fetchAllShops();
      if (!mounted) return;

      InspectedShopProfile? nextSelected = _selectedShop;
      if (nextSelected != null) {
        final match = shops.where((s) => s.shopId == nextSelected!.shopId);
        nextSelected = match.isNotEmpty ? match.first : null;
      }

      setState(() {
        _shops = shops;
        _selectedShop = nextSelected;
        _loadingShops = false;
      });

      if (refreshSelectedSnapshot && nextSelected != null) {
        await _inspectSelectedShop(nextSelected);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _shopsError = 'Failed to load shops from business_profiles: $e';
        _loadingShops = false;
      });
    }
  }

  Future<void> _inspectSelectedShop(InspectedShopProfile shop) async {
    setState(() {
      _selectedShop = shop;
      _loadingSnapshot = true;
      _snapshotError = null;
    });

    try {
      final snapshot = await _service.inspectShop(shop.shopId);
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loadingSnapshot = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _snapshotError = 'Failed to query Supabase cloud data: $e';
        _loadingSnapshot = false;
      });
    }
  }

  /// Confirms and dispatches a one-way remote Force Upload request
  /// (`forceUploadRequestedAt`) to the selected shop's ProTech Manager PC.
  /// Mirrors ProTech Manager's `Force Upload All` (`forceUploadAllData()`):
  /// clears only this shop's old Supabase rows and re-uploads from local MySQL
  /// without ever pulling from Cloud or overwriting Shop PC data.
  Future<void> _confirmAndRequestForceUpload(InspectedShopProfile shop) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final isOnline = shop.isCurrentlyOnline;
        return AlertDialog(
          backgroundColor: _cardBg,
          title: const Row(
            children: [
              Icon(Icons.cloud_upload_rounded, color: Colors.orangeAccent),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Force Upload All (PC → Cloud)',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Target Shop: ${shop.businessName} (${shop.shopId})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      ShopPresenceDot(
                        isOnline: shop.isOnline,
                        lastSeenAt: shop.lastSeenAt,
                        onlinePlatform: shop.onlinePlatform,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isOnline
                            ? 'Shop PC is currently Online (${shop.appVersion ?? 'version unknown'})'
                            : 'Shop PC appears Offline (${shop.appVersion ?? 'version unknown'})',
                        style: TextStyle(
                          color: isOnline
                              ? Colors.greenAccent
                              : Colors.orangeAccent,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orangeAccent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.orangeAccent.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'What this action does (same as ProTech Manager → Force Upload All):',
                          style: TextStyle(
                            color: Colors.orangeAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          '1. Clears only this shop\'s old Supabase rows in: settings, users, customers, products, repairs, sales.\n'
                          '2. Re-uploads all local MySQL rows from the Shop PC to Supabase (strictly one-way PC → Cloud).\n'
                          '3. Never pulls from Cloud and never deletes or overwrites Shop PC data.\n'
                          '4. Safe to retry if interrupted because the Shop PC remains the source of truth.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Note: Sends a dedicated `forceUploadRequestedAt` signal (never triggers two-way `forceSyncRequestedAt`). '
                    'Requires ProTech Manager to listen for `forceUploadRequestedAt`; on v1.0.30, run Settings → Cloud Sync → Force Upload All directly on the Shop PC.',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.white60),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(dialogCtx, true),
              icon: const Icon(Icons.cloud_upload_rounded, size: 18),
              label: const Text('Send Force Upload Request'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade700,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _sendingForceUpload = true);
    try {
      await _service.requestRemoteForceUpload(shop.shopId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Force Upload All request sent to ${shop.businessName}. Click Refresh after upload completes.',
          ),
          backgroundColor: Colors.orange.shade800,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to send Force Upload request: $e'),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _sendingForceUpload = false);
      }
    }
  }

  Future<void> _openShopPickerDialog() async {
    if (_shops.isEmpty) return;

    final picked = await showDialog<InspectedShopProfile>(
      context: context,
      builder: (dialogCtx) {
        String filter = '';
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final q = filter.trim().toLowerCase();
            final onlineCount =
                _shops.where((s) => s.isCurrentlyOnline).length;
            final matches = _shops.where((s) {
              if (q.isEmpty) return true;
              return s.businessName.toLowerCase().contains(q) ||
                  s.shopId.toLowerCase().contains(q) ||
                  s.email.toLowerCase().contains(q) ||
                  s.businessType.toLowerCase().contains(q) ||
                  s.status.toLowerCase().contains(q) ||
                  s.phone.toLowerCase().contains(q) ||
                  (q == 'online' && s.isCurrentlyOnline);
            }).toList();

            return AlertDialog(
              backgroundColor: _cardBg,
              title: Row(
                children: [
                  const Icon(Icons.storefront_rounded, color: _accent),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Select ProTech Manager Shop',
                      style: TextStyle(color: Colors.white, fontSize: 18),
                    ),
                  ),
                  OnlineCountBadge(onlineCount: onlineCount),
                  const SizedBox(width: 10),
                  Text(
                    '${_shops.length} shops',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
              content: SizedBox(
                width: 620,
                height: 460,
                child: Column(
                  children: [
                    TextField(
                      autofocus: true,
                      onChanged: (v) => setDialogState(() => filter = v),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText:
                            'Search by shop name, email, type, status, or shop_id...',
                        hintStyle: const TextStyle(
                          color: Colors.white38,
                          fontSize: 13,
                        ),
                        prefixIcon: const Icon(
                          Icons.search,
                          color: Colors.white54,
                        ),
                        filled: true,
                        fillColor: _surfaceBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: matches.isEmpty
                          ? const Center(
                              child: Text(
                                'No matching shops found.',
                                style: TextStyle(color: Colors.white54),
                              ),
                            )
                          : ListView.separated(
                              itemCount: matches.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(color: Colors.white12, height: 1),
                              itemBuilder: (context, index) {
                                final shop = matches[index];
                                final isSelected =
                                    _selectedShop?.shopId == shop.shopId;
                                return ListTile(
                                  selected: isSelected,
                                  selectedTileColor:
                                      _accent.withValues(alpha: 0.14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor:
                                        _accent.withValues(alpha: 0.18),
                                    child: const Icon(
                                      Icons.store_mall_directory_rounded,
                                      color: Color(0xFF9D96FF),
                                      size: 20,
                                    ),
                                  ),
                                  title: Row(
                                    children: [
                                      ShopPresenceDot(
                                        isOnline: shop.isOnline,
                                        lastSeenAt: shop.lastSeenAt,
                                        onlinePlatform: shop.onlinePlatform,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          shop.businessName,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _buildStatusPill(shop.status),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      '${shop.businessType} • ${shop.email.isNotEmpty ? shop.email : 'No email'} • ID: ${shop.shopId}',
                                      style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 12,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  trailing: isSelected
                                      ? const Icon(
                                          Icons.check_circle,
                                          color: _accent,
                                        )
                                      : null,
                                  onTap: () => Navigator.pop(dialogCtx, shop),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text(
                    'Close',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (picked != null && mounted) {
      await _inspectSelectedShop(picked);
    }
  }

  String _formatDateTime(dynamic raw) {
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty || text == 'null') return '—';
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return text;
    final local = parsed.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
  }

  String _formatMoney(dynamic raw) {
    if (raw == null) return '0.00';
    final numVal =
        raw is num ? raw.toDouble() : double.tryParse(raw.toString());
    if (numVal == null) return raw.toString();
    return numVal.toStringAsFixed(2);
  }

  String _str(dynamic raw, {String fallback = '—'}) {
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty || text == 'null') return fallback;
    return text;
  }

  Future<void> _copyToClipboard(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildDeletedBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.65)),
      ),
      child: const Text(
        'DELETED',
        style: TextStyle(
          color: Colors.redAccent,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _buildStatusPill(String status) {
    final normalized = status.toLowerCase();
    final Color color;
    if (normalized == 'active' || normalized == 'approved') {
      color = Colors.greenAccent;
    } else if (normalized == 'pending' || normalized == 'trial') {
      color = Colors.orangeAccent;
    } else if (normalized == 'suspended' ||
        normalized == 'inactive' ||
        normalized == 'blocked') {
      color = Colors.redAccent;
    } else {
      color = Colors.white60;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildInfoChip(String label, String value, {Color? color}) {
    final c = color ?? Colors.white70;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(color: c, fontSize: 11.5),
      ),
    );
  }

  void _showBillItemsDialog(Map<String, dynamic> sale) {
    final billId = _str(sale['id']);
    final isDeleted = ShopInspectorService.isRowDeleted(sale);
    final items = ShopInspectorService.parseSaleItems(sale['items']);

    String prettyJson;
    try {
      final raw = sale['items'];
      final decoded = raw is String ? jsonDecode(raw) : raw;
      prettyJson = const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (_) {
      prettyJson = _str(sale['items'], fallback: '[]');
    }

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: _cardBg,
          title: Row(
            children: [
              const Icon(Icons.receipt_long_rounded, color: _accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Bill #$billId Items (Read-Only)',
                  style: const TextStyle(color: Colors.white, fontSize: 18),
                ),
              ),
              if (isDeleted) _buildDeletedBadge(),
            ],
          ),
          content: SizedBox(
            width: 660,
            height: 480,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildInfoChip(
                        'Time',
                        _formatDateTime(sale['sale_time']),
                      ),
                      _buildInfoChip(
                        'Customer',
                        _str(
                          sale['customername'] ?? sale['customerName'],
                          fallback: 'Walk-in',
                        ),
                      ),
                      if (_str(
                            sale['customerphone'] ?? sale['customerPhone'],
                            fallback: '',
                          ).isNotEmpty)
                        _buildInfoChip(
                          'Phone',
                          _str(sale['customerphone'] ?? sale['customerPhone']),
                        ),
                      _buildInfoChip('Method', _str(sale['method'])),
                      _buildInfoChip('Cashier', _str(sale['cashiername'])),
                      _buildInfoChip(
                        'Subtotal',
                        _formatMoney(sale['subtotal']),
                      ),
                      _buildInfoChip(
                        'Discount',
                        _formatMoney(sale['discount']),
                      ),
                      _buildInfoChip(
                        'Total',
                        _formatMoney(sale['total']),
                        color: Colors.greenAccent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Parsed Items (${items.length})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (items.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _surfaceBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'No structured items parsed from items JSON.',
                        style: TextStyle(color: Colors.white54),
                      ),
                    )
                  else
                    ...items.asMap().entries.map((entry) {
                      final idx = entry.key + 1;
                      final item = entry.value;
                      final product = item['product'] is Map
                          ? Map<String, dynamic>.from(item['product'] as Map)
                          : const <String, dynamic>{};
                      final name = _str(
                        product['name'] ?? item['name'],
                        fallback: 'Item #$idx',
                      );
                      final category = _str(
                        product['category'] ?? item['category'],
                        fallback: '',
                      );
                      final qty = item['quantity'] ?? item['qty'] ?? 1;
                      final unitPrice =
                          item['unitPrice'] ?? product['price'] ?? item['price'] ?? 0;
                      final qtyNum = qty is num
                          ? qty.toDouble()
                          : (double.tryParse(qty.toString()) ?? 1);
                      final priceNum = unitPrice is num
                          ? unitPrice.toDouble()
                          : (double.tryParse(unitPrice.toString()) ?? 0);
                      final lineTotal = qtyNum * priceNum;
                      final barcodes = ShopInspectorService.parseStringList(
                        item['selectedBarcodes'],
                      );
                      final repairId = product['repairId'];
                      final isRepair = product['isRepair'] == true;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _surfaceBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 13,
                              backgroundColor: _accent.withValues(alpha: 0.2),
                              child: Text(
                                '$idx',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      if (category.isNotEmpty)
                                        Text(
                                          'Category: $category',
                                          style: const TextStyle(
                                            color: Colors.white54,
                                            fontSize: 12,
                                          ),
                                        ),
                                      Text(
                                        'Qty: $qty × ${_formatMoney(priceNum)}',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (isRepair || repairId != null)
                                        Text(
                                          'Repair ID: ${repairId ?? 'Yes'}',
                                          style: const TextStyle(
                                            color: Colors.amberAccent,
                                            fontSize: 12,
                                          ),
                                        ),
                                      if (barcodes.isNotEmpty)
                                        Text(
                                          'Barcodes: ${barcodes.join(', ')}',
                                          style: const TextStyle(
                                            color: Colors.cyanAccent,
                                            fontSize: 12,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _formatMoney(lineTotal),
                              style: const TextStyle(
                                color: Colors.greenAccent,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Raw items JSON',
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            _copyToClipboard(prettyJson, 'Bill #$billId JSON'),
                        icon: const Icon(Icons.copy, size: 15),
                        label: const Text('Copy JSON'),
                      ),
                    ],
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141420),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: SelectableText(
                      prettyJson,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text(
                'Close',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showRepairDetailDialog(Map<String, dynamic> repair) {
    final jobId = _str(repair['id']);
    final isDeleted = ShopInspectorService.isRowDeleted(repair);
    final rawIssue = _str(repair['issue'], fallback: '');

    String issueSummary = rawIssue;
    String? prettyMeta;
    const marker = '[REPAIR_META:';
    final markerIdx = rawIssue.indexOf(marker);
    if (markerIdx != -1) {
      issueSummary = rawIssue.substring(0, markerIdx).trim();
      final endIdx = rawIssue.lastIndexOf(']');
      if (endIdx > markerIdx + marker.length) {
        final rawMeta =
            rawIssue.substring(markerIdx + marker.length, endIdx).trim();
        try {
          prettyMeta =
              const JsonEncoder.withIndent('  ').convert(jsonDecode(rawMeta));
        } catch (_) {
          prettyMeta = rawMeta;
        }
      }
    }

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: _cardBg,
          title: Row(
            children: [
              const Icon(Icons.build_circle_outlined, color: _accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Repair Job #$jobId (Read-Only)',
                  style: const TextStyle(color: Colors.white, fontSize: 18),
                ),
              ),
              if (isDeleted) _buildDeletedBadge(),
            ],
          ),
          content: SizedBox(
            width: 600,
            height: 420,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildInfoChip(
                        'Date',
                        _formatDateTime(repair['repair_date']),
                      ),
                      _buildInfoChip(
                        'Updated',
                        _formatDateTime(repair['updated_at']),
                      ),
                      _buildInfoChip('Status', _str(repair['status'])),
                      _buildInfoChip('Barcode', _str(repair['barcode'])),
                      _buildInfoChip('Cost', _formatMoney(repair['cost'])),
                      _buildInfoChip('Customer', _str(repair['customername'])),
                      _buildInfoChip('Phone', _str(repair['phone'])),
                      _buildInfoChip('Device', _str(repair['device'])),
                      _buildInfoChip('Cashier', _str(repair['cashiername'])),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Reported Issue & Notes',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _surfaceBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      issueSummary.isNotEmpty ? issueSummary : 'No issue notes.',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ),
                  if (prettyMeta != null) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'Parsed REPAIR_META JSON',
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF141420),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: SelectableText(
                        prettyMeta,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text(
                'Close',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildShopSelectorBar() {
    final selected = _selectedShop;
    final onlineCount = _shops.where((s) => s.isCurrentlyOnline).length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: _loadingShops || _shops.isEmpty ? null : _openShopPickerDialog,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _surfaceBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected != null
                        ? _accent.withValues(alpha: 0.5)
                        : Colors.white24,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.storefront_rounded,
                      color: selected != null ? _accent : Colors.white54,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _loadingShops
                          ? const Text(
                              'Loading shops from business_profiles...',
                              style: TextStyle(color: Colors.white70),
                            )
                          : selected == null
                              ? Text(
                                  _shops.isEmpty
                                      ? 'No shops available'
                                      : 'Search & select a ProTech Manager shop (${_shops.length} available)...',
                                  style: const TextStyle(color: Colors.white54),
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        ShopPresenceDot(
                                          isOnline: selected.isOnline,
                                          lastSeenAt: selected.lastSeenAt,
                                          onlinePlatform:
                                              selected.onlinePlatform,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            selected.businessName,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        _buildStatusPill(selected.status),
                                        if (selected.appVersion != null &&
                                            selected.appVersion!.isNotEmpty) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.blueAccent
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: Colors.blueAccent
                                                    .withValues(alpha: 0.45),
                                              ),
                                            ),
                                            child: Text(
                                              selected.appVersion!
                                                      .startsWith('v')
                                                  ? selected.appVersion!
                                                  : 'v${selected.appVersion!}',
                                              style: const TextStyle(
                                                color: Color(0xFF93C5FD),
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${selected.businessType} • '
                                      '${selected.email.isNotEmpty ? selected.email : 'No email'} • '
                                      'shop_id: ${selected.shopId}',
                                      style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 12,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.search_rounded, color: Colors.white70),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_drop_down, color: Colors.white70),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (!_loadingShops) ...[
            OnlineCountBadge(onlineCount: onlineCount),
            const SizedBox(width: 8),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.teal.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.tealAccent.withValues(alpha: 0.4)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, color: Colors.tealAccent, size: 15),
                SizedBox(width: 5),
                Text(
                  'READ-ONLY',
                  style: TextStyle(
                    color: Colors.tealAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (selected != null) ...[
            Tooltip(
              message:
                  'Request Shop PC to clear its old Supabase rows and re-upload all local data (PC → Cloud only, same as ProTech Manager Force Upload All)',
              child: ElevatedButton.icon(
                onPressed: (_loadingShops || _loadingSnapshot || _sendingForceUpload)
                    ? null
                    : () => _confirmAndRequestForceUpload(selected),
                icon: _sendingForceUpload
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.cloud_upload_rounded, size: 18),
                label: Text(
                  _sendingForceUpload ? 'Requesting...' : 'Force Upload All',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade800,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          ElevatedButton.icon(
            onPressed: (_loadingShops || _loadingSnapshot)
                ? null
                : () => _loadShops(refreshSelectedSnapshot: true),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Refresh'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiTile({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    String? subtitle,
  }) {
    return Container(
      constraints: const BoxConstraints(minWidth: 155),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle,
                  style: TextStyle(color: color, fontSize: 10.5),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryKpiStrip(
    InspectedShopProfile shop,
    ShopCloudSnapshot snapshot,
  ) {
    final salesDel = snapshot.sales.deletedCount;
    final repairsDel = snapshot.repairs.deletedCount;
    final customersDel = snapshot.customers.deletedCount;
    final productsDel = snapshot.products.deletedCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _buildKpiTile(
              label: 'Sales Bills',
              value: '${snapshot.sales.totalCount}',
              subtitle: salesDel > 0 ? '$salesDel deleted' : null,
              icon: Icons.receipt_long_rounded,
              color: Colors.blueAccent,
            ),
            _buildKpiTile(
              label: 'Repairs',
              value: '${snapshot.repairs.totalCount}',
              subtitle: repairsDel > 0 ? '$repairsDel deleted' : null,
              icon: Icons.build_rounded,
              color: Colors.orangeAccent,
            ),
            _buildKpiTile(
              label: 'Customers',
              value: '${snapshot.customers.totalCount}',
              subtitle: customersDel > 0 ? '$customersDel deleted' : null,
              icon: Icons.people_alt_rounded,
              color: Colors.purpleAccent,
            ),
            _buildKpiTile(
              label: 'Products',
              value: '${snapshot.products.totalCount}',
              subtitle: productsDel > 0 ? '$productsDel deleted' : null,
              icon: Icons.inventory_2_rounded,
              color: Colors.cyanAccent,
            ),
            _buildKpiTile(
              label: 'Customer App',
              value: shop.showInCustomerApp ? 'Visible' : 'Hidden',
              icon: shop.showInCustomerApp
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
              color: shop.showInCustomerApp
                  ? Colors.greenAccent
                  : Colors.amberAccent,
            ),
            _buildKpiTile(
              label: 'Allowed Tabs',
              value: '${shop.allowedTabs.length}',
              subtitle: shop.allowedTabs.isEmpty
                  ? 'Default / none set'
                  : shop.allowedTabs.take(2).join(', ') +
                      (shop.allowedTabs.length > 2 ? '…' : ''),
              icon: Icons.tab_rounded,
              color: const Color(0xFF9D96FF),
            ),
          ],
        ),
        if (shop.allowedTabs.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white12),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Allowed Tabs:',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                ...shop.allowedTabs.map(
                  (tab) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: _accent.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      tab,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSearchField({
    required TextEditingController controller,
    required String hint,
    required ValueChanged<String> onChanged,
  }) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: const TextStyle(color: Colors.white, fontSize: 13.5),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
        prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 20),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, color: Colors.white54, size: 18),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              )
            : null,
        isDense: true,
        filled: true,
        fillColor: _surfaceBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildTableErrorOrEmpty(SupabaseTableResult table, String emptyMsg) {
    if (table.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Query error: ${table.error}',
            style: const TextStyle(color: Colors.redAccent),
          ),
        ),
      );
    }
    return Center(
      child: Text(
        emptyMsg,
        style: const TextStyle(color: Colors.white54, fontSize: 14),
      ),
    );
  }

  Widget _buildSalesTab(SupabaseTableResult table) {
    final q = _salesQuery.trim().toLowerCase();
    final filtered = table.rows.where((row) {
      if (q.isEmpty) return true;
      final id = _str(row['id'], fallback: '').toLowerCase();
      final cust = _str(
        row['customername'] ?? row['customerName'],
        fallback: '',
      ).toLowerCase();
      final phone = _str(
        row['customerphone'] ?? row['customerPhone'],
        fallback: '',
      ).toLowerCase();
      final cashier = _str(row['cashiername'], fallback: '').toLowerCase();
      final method = _str(row['method'], fallback: '').toLowerCase();
      return id.contains(q) ||
          cust.contains(q) ||
          phone.contains(q) ||
          cashier.contains(q) ||
          method.contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: _buildSearchField(
                  controller: _salesSearchCtrl,
                  hint: 'Search by Bill # (id), customer name, phone, or cashier...',
                  onChanged: (v) => setState(() => _salesQuery = v),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${filtered.length} / ${table.totalCount} bills',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12, height: 1),
        Expanded(
          child: filtered.isEmpty
              ? _buildTableErrorOrEmpty(table, 'No sales bills found for this shop.')
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final row = filtered[index];
                    final isDeleted = ShopInspectorService.isRowDeleted(row);
                    final billId = _str(row['id']);
                    final customer = _str(
                      row['customername'] ?? row['customerName'],
                      fallback: 'Walk-in',
                    );
                    final items = ShopInspectorService.parseSaleItems(row['items']);

                    return InkWell(
                      onTap: () => _showBillItemsDialog(row),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _surfaceBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDeleted
                                ? Colors.redAccent.withValues(alpha: 0.5)
                                : Colors.white12,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'Bill #$billId',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        customer,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      if (isDeleted) ...[
                                        const SizedBox(width: 8),
                                        _buildDeletedBadge(),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _buildInfoChip(
                                        'Time',
                                        _formatDateTime(row['sale_time']),
                                      ),
                                      _buildInfoChip(
                                        'Method',
                                        _str(row['method']),
                                      ),
                                      _buildInfoChip(
                                        'Cashier',
                                        _str(row['cashiername']),
                                      ),
                                      _buildInfoChip(
                                        'Discount',
                                        _formatMoney(row['discount']),
                                      ),
                                      _buildInfoChip(
                                        'Items',
                                        '${items.length}',
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  _formatMoney(row['total']),
                                  style: TextStyle(
                                    color: isDeleted
                                        ? Colors.redAccent
                                        : Colors.greenAccent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'View items JSON →',
                                  style: TextStyle(
                                    color: Color(0xFF9D96FF),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildRepairsTab(SupabaseTableResult table) {
    final q = _repairsQuery.trim().toLowerCase();
    final filtered = table.rows.where((row) {
      if (q.isEmpty) return true;
      final id = _str(row['id'], fallback: '').toLowerCase();
      final barcode = _str(row['barcode'], fallback: '').toLowerCase();
      final phone = _str(row['phone'], fallback: '').toLowerCase();
      final device = _str(row['device'], fallback: '').toLowerCase();
      final customer = _str(row['customername'], fallback: '').toLowerCase();
      final status = _str(row['status'], fallback: '').toLowerCase();
      return id.contains(q) ||
          barcode.contains(q) ||
          phone.contains(q) ||
          device.contains(q) ||
          customer.contains(q) ||
          status.contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: _buildSearchField(
                  controller: _repairsSearchCtrl,
                  hint: 'Search by Job # (id), phone, device, customer, or status...',
                  onChanged: (v) => setState(() => _repairsQuery = v),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${filtered.length} / ${table.totalCount} repairs',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12, height: 1),
        Expanded(
          child: filtered.isEmpty
              ? _buildTableErrorOrEmpty(table, 'No repairs found for this shop.')
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final row = filtered[index];
                    final isDeleted = ShopInspectorService.isRowDeleted(row);
                    final jobId = _str(row['id']);

                    return InkWell(
                      onTap: () => _showRepairDetailDialog(row),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _surfaceBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDeleted
                                ? Colors.redAccent.withValues(alpha: 0.5)
                                : Colors.white12,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'Job #$jobId',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          _str(row['device']),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _buildStatusPill(_str(row['status'])),
                                      if (isDeleted) ...[
                                        const SizedBox(width: 8),
                                        _buildDeletedBadge(),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _buildInfoChip(
                                        'Date',
                                        _formatDateTime(row['repair_date']),
                                      ),
                                      _buildInfoChip(
                                        'Customer',
                                        _str(row['customername']),
                                      ),
                                      _buildInfoChip(
                                        'Phone',
                                        _str(row['phone']),
                                      ),
                                      _buildInfoChip(
                                        'Cashier',
                                        _str(row['cashiername']),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  _formatMoney(row['cost']),
                                  style: const TextStyle(
                                    color: Colors.orangeAccent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Inspect details →',
                                  style: TextStyle(
                                    color: Color(0xFF9D96FF),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildCustomersTab(SupabaseTableResult table) {
    final q = _customersQuery.trim().toLowerCase();
    final filtered = table.rows.where((row) {
      if (q.isEmpty) return true;
      final id = _str(row['id'], fallback: '').toLowerCase();
      final name = _str(row['name'], fallback: '').toLowerCase();
      final phone = _str(row['phone'], fallback: '').toLowerCase();
      final nic = _str(row['nic'], fallback: '').toLowerCase();
      return id.contains(q) ||
          name.contains(q) ||
          phone.contains(q) ||
          nic.contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: _buildSearchField(
                  controller: _customersSearchCtrl,
                  hint: 'Search by ID, customer name, phone, or NIC...',
                  onChanged: (v) => setState(() => _customersQuery = v),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${filtered.length} / ${table.totalCount} customers',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12, height: 1),
        Expanded(
          child: filtered.isEmpty
              ? _buildTableErrorOrEmpty(
                  table,
                  'No customers found for this shop.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final row = filtered[index];
                    final isDeleted = ShopInspectorService.isRowDeleted(row);
                    final credit =
                        double.tryParse(_str(row['credit'], fallback: '0')) ??
                            0;

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _surfaceBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDeleted
                              ? Colors.redAccent.withValues(alpha: 0.5)
                              : Colors.white12,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                Colors.purpleAccent.withValues(alpha: 0.16),
                            child: const Icon(
                              Icons.person_outline,
                              color: Colors.purpleAccent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '#${_str(row['id'])}  ${_str(row['name'])}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    if (isDeleted) ...[
                                      const SizedBox(width: 8),
                                      _buildDeletedBadge(),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    _buildInfoChip('Phone', _str(row['phone'])),
                                    _buildInfoChip('NIC', _str(row['nic'])),
                                    if (_str(row['address'], fallback: '')
                                        .isNotEmpty)
                                      _buildInfoChip(
                                        'Address',
                                        _str(row['address']),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Credit',
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                _formatMoney(credit),
                                style: TextStyle(
                                  color: credit > 0
                                      ? Colors.amberAccent
                                      : Colors.white70,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildProductsTab(SupabaseTableResult table) {
    final q = _productsQuery.trim().toLowerCase();
    final filtered = table.rows.where((row) {
      if (q.isEmpty) return true;
      final id = _str(row['id'], fallback: '').toLowerCase();
      final name = _str(row['name'], fallback: '').toLowerCase();
      final category = _str(row['category'], fallback: '').toLowerCase();
      final barcodes = _str(row['barcodes'], fallback: '').toLowerCase();
      return id.contains(q) ||
          name.contains(q) ||
          category.contains(q) ||
          barcodes.contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: _buildSearchField(
                  controller: _productsSearchCtrl,
                  hint: 'Search by ID, product name, category, or barcode...',
                  onChanged: (v) => setState(() => _productsQuery = v),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${filtered.length} / ${table.totalCount} products',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12, height: 1),
        Expanded(
          child: filtered.isEmpty
              ? _buildTableErrorOrEmpty(
                  table,
                  'No products found for this shop.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final row = filtered[index];
                    final isDeleted = ShopInspectorService.isRowDeleted(row);
                    final barcodes = ShopInspectorService.parseStringList(
                      row['barcodes'],
                    );

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _surfaceBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDeleted
                              ? Colors.redAccent.withValues(alpha: 0.5)
                              : Colors.white12,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '#${_str(row['id'])}  ${_str(row['name'])}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isDeleted) ...[
                                      const SizedBox(width: 8),
                                      _buildDeletedBadge(),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    _buildInfoChip(
                                      'Category',
                                      _str(row['category']),
                                    ),
                                    _buildInfoChip(
                                      'Cost',
                                      _formatMoney(row['costprice']),
                                    ),
                                    _buildInfoChip(
                                      'Qty',
                                      _str(row['qty'], fallback: '0'),
                                      color: Colors.cyanAccent,
                                    ),
                                    _buildInfoChip(
                                      'Barcodes',
                                      barcodes.isEmpty
                                          ? '—'
                                          : barcodes.join(', '),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Price',
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                _formatMoney(row['price']),
                                style: const TextStyle(
                                  color: Colors.greenAccent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSettingsTab(SupabaseTableResult table) {
    if (table.rows.isEmpty) {
      return _buildTableErrorOrEmpty(
        table,
        'No live Supabase settings row found for this shop_id.',
      );
    }

    const priorityKeys = [
      'id',
      'shop_id',
      'shop_name',
      'shop_phone',
      'shop_address',
      'login_mode',
      'active_payment_methods',
      'theme_color',
      'is_dark_mode',
      'manager_perms',
      'cashier_perms',
      'receipt_message',
    ];

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: table.rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (context, rowIdx) {
        final row = table.rows[rowIdx];
        final orderedKeys = <String>[
          ...priorityKeys.where((k) => row.containsKey(k)),
          ...row.keys.where((k) => !priorityKeys.contains(k)),
        ];

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _surfaceBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.settings_outlined, color: _accent, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    table.rows.length == 1
                        ? 'Live Supabase Settings Row'
                        : 'Settings Row #${rowIdx + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...orderedKeys.map((key) {
                final val = row[key];
                final display = val == null ? 'null' : val.toString();
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.white10)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 210,
                        child: Text(
                          key,
                          style: const TextStyle(
                            color: Color(0xFF9D96FF),
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SelectableText(
                          display,
                          style: TextStyle(
                            color: val == null ? Colors.white38 : Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedShop;
    final snapshot = _snapshot;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildShopSelectorBar(),
        if (_shopsError != null) ...[
          const SizedBox(height: 10),
          Text(
            _shopsError!,
            style: const TextStyle(color: Colors.redAccent, fontSize: 13),
          ),
        ],
        const SizedBox(height: 14),
        if (selected == null)
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.manage_search_rounded,
                      size: 64,
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Select a ProTech Manager shop to inspect live cloud data',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Strictly read-only inspector scoped by shop_id (including deleted records).',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _loadingShops || _shops.isEmpty
                          ? null
                          : _openShopPickerDialog,
                      icon: const Icon(Icons.storefront_rounded),
                      label: const Text('Choose Shop'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (_loadingSnapshot)
          const Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text(
                    'Loading live Supabase cloud tables...',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          )
        else if (_snapshotError != null)
          Expanded(
            child: Center(
              child: Text(
                _snapshotError!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          )
        else if (snapshot != null) ...[
          _buildSummaryKpiStrip(selected, snapshot),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white12),
            ),
            child: TabBar(
              controller: _subTabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              indicatorColor: _accent,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white54,
              tabs: [
                Tab(text: 'Sales Bills (${snapshot.sales.totalCount})'),
                Tab(text: 'Repairs (${snapshot.repairs.totalCount})'),
                Tab(text: 'Customers (${snapshot.customers.totalCount})'),
                Tab(text: 'Products (${snapshot.products.totalCount})'),
                Tab(text: 'Settings (${snapshot.settings.totalCount})'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: TabBarView(
                controller: _subTabController,
                children: [
                  _buildSalesTab(snapshot.sales),
                  _buildRepairsTab(snapshot.repairs),
                  _buildCustomersTab(snapshot.customers),
                  _buildProductsTab(snapshot.products),
                  _buildSettingsTab(snapshot.settings),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
