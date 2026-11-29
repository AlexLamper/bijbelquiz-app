import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart' show PackageType;

import 'package:bijbelquiz_mobile/features/premium/data/price_test.dart';
import 'package:bijbelquiz_mobile/features/premium/domain/premium_plan.dart';

void main() {
  test('server answer: running arm with its offering', () {
    final arm = PriceTestArm.fromJson({
      'test': 'bq-prijs-1',
      'running': true,
      'arm': 'hoog',
      'offering': 'prijs_hoog',
    });
    expect(arm.offering, 'prijs_hoog');
    expect(arm.eventProps, {'priceTest': 'bq-prijs-1', 'arm': 'hoog'});
  });

  test(
    'server answer: control or off means the current offering, no props',
    () {
      final control = PriceTestArm.fromJson({
        'test': 'bq-prijs-1',
        'running': true,
        'arm': 'controle',
        'offering': null,
      });
      expect(control.offering, isNull);
      expect(control.eventProps, isNotNull);

      final off = PriceTestArm.fromJson({
        'test': 'bq-prijs-1',
        'running': false,
        'arm': 'controle',
      });
      expect(off.eventProps, isNull);
      expect(PriceTestArm.fromJson(const {}), PriceTestArm.none);
    },
  );

  test('price-test products map to their plan', () {
    expect(
      planForPackage(
        packageType: PackageType.custom,
        productId: 'bijbelquiz_premium_monthly_laag',
      ),
      PremiumPlan.monthly,
    );
    expect(
      planForPackage(
        packageType: PackageType.custom,
        productId: 'bijbelquiz_premium_yearly_hoog:yearly',
      ),
      PremiumPlan.yearly,
    );
    expect(
      planForPackage(
        packageType: PackageType.custom,
        productId: 'bijbelquiz_premium_lifetime_laag',
      ),
      PremiumPlan.lifetime,
    );
    expect(
      planForPackage(
        packageType: PackageType.custom,
        productId: 'something_else',
      ),
      isNull,
    );
  });
}
