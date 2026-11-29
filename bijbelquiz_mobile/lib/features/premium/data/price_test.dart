import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/api/api_client.dart';
import '../../auth/present/auth_controller.dart';

/// The Premium price test: which RevenueCat offering this player sees.
///
/// The server decides (`GET /api/mobile/price-test`, see `src/lib/price-test.ts`
/// in the website repo): a signed-in player gets the arm stored on the account -
/// the same one the website uses - and a guest the arm their install id hashes
/// to, which the account adopts on sign-up. The app only asks and obeys.
///
/// Anything that goes wrong (offline, old server, timeout) means "no test":
/// the current offering, today's prices, no arm on the events. A price test
/// must never be the reason the paywall does not load.
@immutable
class PriceTestArm {
  const PriceTestArm({
    this.test,
    this.arm = control,
    this.offering,
    this.running = false,
  });

  static const String control = 'controle';

  /// No test: the current offering.
  static const PriceTestArm none = PriceTestArm();

  final String? test;
  final String arm;

  /// RevenueCat offering id to show; null for the current one.
  final String? offering;

  /// The test is splitting players in the app right now.
  final bool running;

  factory PriceTestArm.fromJson(Map<String, dynamic> json) {
    final offering = json['offering'];
    return PriceTestArm(
      test: json['test'] is String ? json['test'] as String : null,
      arm: json['arm'] is String ? json['arm'] as String : control,
      offering: offering is String && offering.isNotEmpty ? offering : null,
      running: json['running'] == true,
    );
  }

  /// Props for the funnel events, or null when not in a running test.
  Map<String, Object?>? get eventProps =>
      running && test != null ? {'priceTest': test, 'arm': arm} : null;

  @override
  bool operator ==(Object other) =>
      other is PriceTestArm &&
      other.test == test &&
      other.arm == arm &&
      other.offering == offering &&
      other.running == running;

  @override
  int get hashCode => Object.hash(test, arm, offering, running);
}

/// A seam for tests; the real one asks the server.
abstract class PriceTestSource {
  Future<PriceTestArm> current();

  /// Forget the cached answer (sign-in / sign-out changes the arm source).
  void reset();
}

final priceTestSourceProvider = Provider<PriceTestSource>(
  (ref) => PriceTestRepository(
    ref.watch(apiClientProvider),
    ref.watch(analyticsProvider),
  ),
);

class PriceTestRepository implements PriceTestSource {
  PriceTestRepository(this._api, this._analytics);

  static const Duration _timeout = Duration(seconds: 4);

  final ApiClient _api;
  final Analytics _analytics;
  Future<PriceTestArm>? _pending;

  @override
  Future<PriceTestArm> current() => _pending ??= _fetch();

  @override
  void reset() => _pending = null;

  Future<PriceTestArm> _fetch() async {
    try {
      final subject = await _analytics.installId();
      final response = await _api.dio
          .get<Map<String, dynamic>>(
            '/mobile/price-test',
            queryParameters: {'subject': subject},
          )
          .timeout(_timeout);
      final data = response.data;
      final arm = data == null
          ? PriceTestArm.none
          : PriceTestArm.fromJson(data);
      _analytics.setPriceTest(arm.eventProps);
      unawaited(_tagRevenueCat(arm));
      return arm;
    } catch (error) {
      // Not cached: the next paywall asks again.
      _pending = null;
      _analytics.setPriceTest(null);
      return PriceTestArm.none;
    }
  }

  /// RevenueCat's own charts can then be split by arm too.
  Future<void> _tagRevenueCat(PriceTestArm arm) async {
    if (kIsWeb || !arm.running || arm.test == null) return;
    try {
      if (!await Purchases.isConfigured) return;
      await Purchases.setAttributes({
        'price_test': arm.test!,
        'price_arm': arm.arm,
      });
    } catch (_) {
      // Attribution only.
    }
  }
}
