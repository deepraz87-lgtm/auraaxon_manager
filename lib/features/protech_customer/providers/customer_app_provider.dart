import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/customer_app_service.dart';

final customerAppServiceProvider = Provider<CustomerAppService>((ref) {
  return CustomerAppService();
});

final customerAppShopsStreamProvider =
    StreamProvider<List<CustomerAppShop>>((ref) {
  return ref.watch(customerAppServiceProvider).watchShops();
});

final customerAppConfigStreamProvider =
    StreamProvider<CustomerAppConfig>((ref) {
  return ref.watch(customerAppServiceProvider).watchAppConfig();
});

final customerEcosystemMetricsProvider =
    FutureProvider<CustomerEcosystemMetrics>((ref) async {
  return ref.watch(customerAppServiceProvider).fetchEcosystemMetrics();
});
