import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/customer_app_provider.dart';
import '../services/customer_app_service.dart';

class ProtechCustomerPage extends ConsumerStatefulWidget {
  const ProtechCustomerPage({super.key});

  @override
  ConsumerState<ProtechCustomerPage> createState() =>
      _ProtechCustomerPageState();
}

class _ProtechCustomerPageState extends ConsumerState<ProtechCustomerPage>
    with SingleTickerProviderStateMixin {
  static const Color _accent = Color(0xFF00BFA6);
  static const Color _cardBg = Color(0xFF252538);
  static const Color _scaffoldBg = Color(0xFF1E1E2C);

  late TabController _tabController;

  // Tab 1: Shops & Visibility
  String _shopSearch = '';
  String _visibilityFilter = 'All'; // All, Visible, Hidden

  // Tab 2: Customer Lookup
  final TextEditingController _phoneSearchCtrl = TextEditingController();
  bool _isSearchingCustomer = false;
  CustomerLookupResult? _lookupResult;
  String? _lookupError;

  // Tab 3: Deep-Link Builder & Global Config
  String? _deepLinkShopId;
  String _deepLinkTab = 'home';
  final TextEditingController _deepLinkPhoneCtrl = TextEditingController();
  final TextEditingController _deepLinkCodeCtrl = TextEditingController();

  final TextEditingController _bannerCtrl = TextEditingController();
  final TextEditingController _supportPhoneCtrl = TextEditingController();
  final TextEditingController _androidVersionCtrl = TextEditingController();
  final TextEditingController _androidApkUrlCtrl = TextEditingController();
  bool _maintenanceMode = false;
  bool _configHydrated = false;
  bool _savingConfig = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _phoneSearchCtrl.dispose();
    _deepLinkPhoneCtrl.dispose();
    _deepLinkCodeCtrl.dispose();
    _bannerCtrl.dispose();
    _supportPhoneCtrl.dispose();
    _androidVersionCtrl.dispose();
    _androidApkUrlCtrl.dispose();
    super.dispose();
  }

  String _formatLkr(double amount) {
    final rounded = amount.toStringAsFixed(0);
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    return 'LKR ${rounded.replaceAllMapped(reg, (m) => '${m[1]},')}';
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard.'),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _runCustomerLookup() async {
    final raw = _phoneSearchCtrl.text.trim();
    if (CustomerAppService.normalizePhoneCore(raw).length < 7) {
      setState(() {
        _lookupError = 'Enter a valid mobile number (at least 7 digits).';
        _lookupResult = null;
      });
      return;
    }

    setState(() {
      _isSearchingCustomer = true;
      _lookupError = null;
    });

    try {
      final result = await ref
          .read(customerAppServiceProvider)
          .lookupCustomerByPhone(raw);
      if (!mounted) return;
      setState(() {
        _lookupResult = result;
        _isSearchingCustomer = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lookupError = 'Lookup failed: $e';
        _isSearchingCustomer = false;
      });
    }
  }

  Future<void> _toggleShopVisibility(CustomerAppShop shop, bool visible) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(customerAppServiceProvider)
          .setShopVisibility(shop.id, visible);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            visible
                ? '"${shop.name}" is now visible in ProTech Customer App.'
                : '"${shop.name}" is now hidden from ProTech Customer App.',
          ),
          backgroundColor: visible ? Colors.green : Colors.orange,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to update shop visibility: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _saveGlobalConfig() async {
    setState(() => _savingConfig = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(customerAppServiceProvider).saveAppConfig(
            CustomerAppConfig(
              maintenanceMode: _maintenanceMode,
              announcementBanner: _bannerCtrl.text,
              supportPhone: _supportPhoneCtrl.text,
              latestAndroidVersion: _androidVersionCtrl.text,
              androidApkUrl: _androidApkUrlCtrl.text,
            ),
          );
      messenger.showSnackBar(
        const SnackBar(
          content: Text('ProTech Customer App settings saved!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to save settings: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _savingConfig = false);
    }
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildShopsTab(List<CustomerAppShop> shops) {
    final q = _shopSearch.trim().toLowerCase();
    final filtered = shops.where((s) {
      if (_visibilityFilter == 'Visible' && !s.showInCustomerApp) return false;
      if (_visibilityFilter == 'Hidden' && s.showInCustomerApp) return false;
      if (q.isEmpty) return true;
      return s.name.toLowerCase().contains(q) ||
          s.businessType.toLowerCase().contains(q) ||
          s.phone.toLowerCase().contains(q) ||
          s.id.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 320,
                child: TextField(
                  onChanged: (v) => setState(() => _shopSearch = v),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Search shop name, phone, type, or ID...',
                    hintStyle:
                        const TextStyle(color: Colors.white38, fontSize: 13),
                    prefixIcon:
                        const Icon(Icons.search, color: Colors.white54, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: _scaffoldBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'All', label: Text('All')),
                  ButtonSegment(value: 'Visible', label: Text('Visible')),
                  ButtonSegment(value: 'Hidden', label: Text('Hidden')),
                ],
                selected: {_visibilityFilter},
                onSelectionChanged: (s) =>
                    setState(() => _visibilityFilter = s.first),
                style: ButtonStyle(
                  foregroundColor: WidgetStateProperty.all(Colors.white),
                ),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12, height: 1),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    'No shops match this filter.',
                    style: TextStyle(color: Colors.white54),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) =>
                      const Divider(color: Colors.white12),
                  itemBuilder: (context, index) {
                    final shop = filtered[index];
                    final shopLink = CustomerAppService.buildCustomerAppLink(
                      shopId: shop.id,
                    );

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: (shop.showInCustomerApp
                                  ? _accent
                                  : Colors.white24)
                              .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.storefront_rounded,
                          color: shop.showInCustomerApp
                              ? _accent
                              : Colors.white38,
                        ),
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              shop.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              shop.businessType,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          if (!shop.isLicenseActive) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Pending License',
                                style: TextStyle(
                                  color: Colors.orangeAccent,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${shop.phone.isNotEmpty ? shop.phone : 'No phone'} • ID: ${shop.id}',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      trailing: Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.copy_rounded,
                              color: Colors.white70,
                              size: 19,
                            ),
                            tooltip: 'Copy Customer App Link',
                            onPressed: () => _copyText(
                              shopLink,
                              'Shop link for ${shop.name}',
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              color: _accent,
                              size: 19,
                            ),
                            tooltip: 'Open in ProTech Customer App',
                            onPressed: () => _openUrl(shopLink),
                          ),
                          const SizedBox(width: 4),
                          Tooltip(
                            message: shop.showInCustomerApp
                                ? 'Visible in ProTech Customer App'
                                : 'Hidden from ProTech Customer App',
                            child: Switch(
                              value: shop.showInCustomerApp,
                              activeThumbColor: _accent,
                              onChanged: (val) =>
                                  _toggleShopVisibility(shop, val),
                            ),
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

  Widget _buildCustomerLookupTab(List<CustomerAppShop> shops) {
    final shopNameById = {for (final s in shops) s.id: s.name};

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _phoneSearchCtrl,
                  onSubmitted: (_) => _runCustomerLookup(),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText:
                        'Enter customer mobile number (e.g. 0771234567 or +94771234567)...',
                    hintStyle:
                        const TextStyle(color: Colors.white38, fontSize: 13),
                    prefixIcon:
                        const Icon(Icons.phone_android, color: _accent),
                    filled: true,
                    fillColor: _scaffoldBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _isSearchingCustomer ? null : _runCustomerLookup,
                icon: _isSearchingCustomer
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.search),
                label: const Text('Inspect Customer'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                ),
              ),
            ],
          ),
          if (_lookupError != null) ...[
            const SizedBox(height: 12),
            Text(_lookupError!, style: const TextStyle(color: Colors.redAccent)),
          ],
          const SizedBox(height: 20),
          Expanded(
            child: _lookupResult == null
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.person_search_rounded,
                          size: 56,
                          color: Colors.white24,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Look up any customer across all ProTech POS shops',
                          style: TextStyle(color: Colors.white70, fontSize: 15),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'View receipts, repair tracking status, and loyalty points synced to ProTech Customer App.',
                          style: TextStyle(color: Colors.white38, fontSize: 12.5),
                        ),
                      ],
                    ),
                  )
                : _buildLookupDetails(_lookupResult!, shopNameById),
          ),
        ],
      ),
    );
  }

  Widget _buildLookupDetails(
    CustomerLookupResult res,
    Map<String, String> shopNameById,
  ) {
    final previewLink = CustomerAppService.buildCustomerAppLink(
      phone: _phoneSearchCtrl.text.trim(),
      shopId: res.shopIds.isNotEmpty ? res.shopIds.first : null,
    );

    if (res.customerRecords.isEmpty &&
        res.receipts.isEmpty &&
        res.repairs.isEmpty) {
      return Center(
        child: Text(
          'No records found for phone ending in "${res.normalizedPhone}".',
          style: const TextStyle(color: Colors.white60, fontSize: 15),
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _accent.withValues(alpha: 0.35)),
            ),
            child: Wrap(
              spacing: 20,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      res.displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Phone: ${_phoneSearchCtrl.text.trim()} • ${res.shopIds.length} Shop(s) • ${res.receipts.length} Receipt(s) • ${res.repairs.length} Repair(s)',
                      style:
                          const TextStyle(color: Colors.white60, fontSize: 12.5),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Chip(
                      backgroundColor: _accent.withValues(alpha: 0.16),
                      label: Text(
                        'Total: ${_formatLkr(res.totalSpent)}',
                        style: const TextStyle(
                          color: Color(0xFF64FFDA),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Chip(
                      backgroundColor:
                          Colors.amberAccent.withValues(alpha: 0.14),
                      label: Text(
                        '${res.estimatedLoyaltyPoints} pts',
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _copyText(previewLink, 'Customer portal link'),
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy Link'),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openUrl(previewLink),
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('Preview App'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (res.repairs.isNotEmpty) ...[
            Text(
              'Repair Jobs (${res.repairs.length})',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 8),
            ...res.repairs.take(10).map((r) {
              final sid = (r['shop_id'] ?? '').toString();
              final shopLabel = shopNameById[sid] ?? sid;
              final device =
                  (r['device_model'] ?? r['device'] ?? 'Device').toString();
              final issue = (r['issue'] ?? r['problem'] ?? '').toString();
              final status = (r['status'] ?? 'Pending').toString();
              return Card(
                color: _scaffoldBg,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading:
                      const Icon(Icons.build_circle_outlined, color: _accent),
                  title: Text(
                    '$device — $status',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '$shopLabel${issue.isNotEmpty ? ' • $issue' : ''}',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ),
              );
            }),
            const SizedBox(height: 14),
          ],
          if (res.receipts.isNotEmpty) ...[
            Text(
              'Recent Receipts (${res.receipts.length})',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 8),
            ...res.receipts.take(15).map((r) {
              final sid = (r['shop_id'] ?? '').toString();
              final shopLabel = shopNameById[sid] ?? sid;
              final total = double.tryParse(
                    (r['total'] ?? r['grand_total'] ?? '0').toString(),
                  ) ??
                  0.0;
              final dateStr = (r['sale_time'] ?? r['created_at'] ?? '')
                  .toString()
                  .split('T')
                  .first;
              return Card(
                color: _scaffoldBg,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(
                    Icons.receipt_long_rounded,
                    color: Color(0xFF6C63FF),
                  ),
                  title: Text(
                    'Bill #${r['id'] ?? '—'} • ${_formatLkr(total)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '$shopLabel • $dateStr',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildAppControlsTab(
    List<CustomerAppShop> shops,
    AsyncValue<CustomerAppConfig> configAsync,
  ) {
    configAsync.whenData((cfg) {
      if (!_configHydrated) {
        _configHydrated = true;
        _maintenanceMode = cfg.maintenanceMode;
        _bannerCtrl.text = cfg.announcementBanner;
        _supportPhoneCtrl.text = cfg.supportPhone;
        _androidVersionCtrl.text = cfg.latestAndroidVersion;
        _androidApkUrlCtrl.text = cfg.androidApkUrl;
      }
    });

    final validShopIds = shops.map((s) => s.id).toSet();
    final selectedShop =
        (_deepLinkShopId != null && validShopIds.contains(_deepLinkShopId))
            ? _deepLinkShopId
            : null;
    final generatedUrl = CustomerAppService.buildCustomerAppLink(
      shopId: selectedShop,
      tab: _deepLinkTab,
      phone: _deepLinkPhoneCtrl.text,
      code: _deepLinkCodeCtrl.text,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Deep-Link & Invite Generator
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.link_rounded, color: _accent),
                    SizedBox(width: 8),
                    Text(
                      'Shop & Customer Deep-Link Generator',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 260,
                      child: DropdownButtonFormField<String?>(
                        value: selectedShop,
                        dropdownColor: _cardBg,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Target Shop (Optional)',
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All / General Portal'),
                          ),
                          ...shops.map(
                            (s) => DropdownMenuItem<String?>(
                              value: s.id,
                              child: Text(
                                s.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _deepLinkShopId = v),
                      ),
                    ),
                    SizedBox(
                      width: 180,
                      child: DropdownButtonFormField<String>(
                        value: _deepLinkTab,
                        dropdownColor: _cardBg,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Opening Tab',
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'home', child: Text('Home')),
                          DropdownMenuItem(
                              value: 'catalog', child: Text('Catalog')),
                          DropdownMenuItem(
                              value: 'receipts', child: Text('Receipts')),
                          DropdownMenuItem(
                              value: 'repairs', child: Text('Repairs')),
                          DropdownMenuItem(
                              value: 'profile', child: Text('Profile')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _deepLinkTab = v);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: TextField(
                        controller: _deepLinkPhoneCtrl,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Phone (Optional)',
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 180,
                      child: TextField(
                        controller: _deepLinkCodeCtrl,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Barcode/Code (Optional)',
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _accent.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          generatedUrl,
                          style: const TextStyle(
                            color: Color(0xFF64FFDA),
                            fontSize: 13,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy_rounded,
                            color: Colors.white70),
                        tooltip: 'Copy Generated Link',
                        onPressed: () =>
                            _copyText(generatedUrl, 'Deep-link URL'),
                      ),
                      IconButton(
                        icon: const Icon(Icons.open_in_new_rounded,
                            color: _accent),
                        tooltip: 'Open Generated Link',
                        onPressed: () => _openUrl(generatedUrl),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 2. Central App Settings
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.tune_rounded, color: Color(0xFF6C63FF)),
                    SizedBox(width: 8),
                    Text(
                      'Customer App Global Controls',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Maintenance Mode',
                    style: TextStyle(color: Colors.white),
                  ),
                  subtitle: const Text(
                    'Store a global maintenance flag in app_config/protech_customer',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  value: _maintenanceMode,
                  activeThumbColor: Colors.orangeAccent,
                  onChanged: (v) => setState(() => _maintenanceMode = v),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bannerCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Global Announcement Banner (Optional)',
                    hintText: 'e.g. Track your bills & repairs live!',
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _supportPhoneCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Support WhatsApp / Hotline',
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _androidVersionCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Latest Android Version',
                          hintText: '1.0.0',
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _androidApkUrlCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Android APK / Play Store URL',
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    onPressed: _savingConfig ? null : _saveGlobalConfig,
                    icon: const Icon(Icons.save_rounded, size: 18),
                    label: Text(_savingConfig ? 'Saving...' : 'Save Settings'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6C63FF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 3. Technical Info Strip
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Wrap(
              spacing: 24,
              runSpacing: 8,
              children: const [
                Text(
                  'Hosting: https://protech-customer.web.app',
                  style: TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
                Text(
                  'Firebase: ${CustomerAppService.firebaseProjectId}',
                  style: TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
                Text(
                  'Android Package: ${CustomerAppService.androidPackageName}',
                  style: TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shopsAsync = ref.watch(customerAppShopsStreamProvider);
    final metricsAsync = ref.watch(customerEcosystemMetricsProvider);
    final configAsync = ref.watch(customerAppConfigStreamProvider);
    final isMobile = MediaQuery.of(context).size.width < 700;

    final shops = shopsAsync.valueOrNull ?? const <CustomerAppShop>[];
    final visibleCount = shops.where((s) => s.showInCustomerApp).length;
    final hiddenCount = shops.length - visibleCount;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      body: Padding(
        padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ProTech Customer Hub',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isMobile ? 22 : 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Manage shop visibility, inspect customer receipts/repairs & generate invite links',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        ref.invalidate(customerEcosystemMetricsProvider);
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Refresh Stats'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () =>
                          _openUrl(CustomerAppService.liveAppUrl),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Open Live App'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            // KPI Row
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildKpiCard(
                    title: 'Visible Shops',
                    value: '$visibleCount',
                    icon: Icons.storefront_rounded,
                    color: _accent,
                  ),
                  const SizedBox(width: 12),
                  _buildKpiCard(
                    title: 'Hidden Shops',
                    value: '$hiddenCount',
                    icon: Icons.visibility_off_outlined,
                    color: Colors.orangeAccent,
                  ),
                  const SizedBox(width: 12),
                  _buildKpiCard(
                    title: 'Total Customers',
                    value: metricsAsync.when(
                      data: (m) => '${m.totalCustomers}',
                      loading: () => '...',
                      error: (_, __) => '—',
                    ),
                    icon: Icons.people_outline_rounded,
                    color: const Color(0xFF6C63FF),
                  ),
                  const SizedBox(width: 12),
                  _buildKpiCard(
                    title: 'Synced Receipts',
                    value: metricsAsync.when(
                      data: (m) => '${m.totalSales}',
                      loading: () => '...',
                      error: (_, __) => '—',
                    ),
                    icon: Icons.receipt_long_rounded,
                    color: Colors.lightBlueAccent,
                  ),
                  const SizedBox(width: 12),
                  _buildKpiCard(
                    title: 'Repair Jobs',
                    value: metricsAsync.when(
                      data: (m) => '${m.totalRepairs}',
                      loading: () => '...',
                      error: (_, __) => '—',
                    ),
                    icon: Icons.build_outlined,
                    color: Colors.amberAccent,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Container(
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorColor: _accent,
                indicatorWeight: 3,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white54,
                labelStyle:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                tabs: [
                  Tab(
                    icon: const Icon(Icons.storefront_outlined, size: 18),
                    text: 'Shops & Visibility (${shops.length})',
                  ),
                  const Tab(
                    icon: Icon(Icons.person_search_outlined, size: 18),
                    text: 'Customer Lookup',
                  ),
                  const Tab(
                    icon: Icon(Icons.tune_outlined, size: 18),
                    text: 'Links & App Controls',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: shopsAsync.when(
                  data: (shopList) => TabBarView(
                    controller: _tabController,
                    children: [
                      _buildShopsTab(shopList),
                      _buildCustomerLookupTab(shopList),
                      _buildAppControlsTab(shopList, configAsync),
                    ],
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, _) => Center(
                    child: Text(
                      'Error loading shops: $err',
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
