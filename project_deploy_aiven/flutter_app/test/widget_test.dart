import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/main.dart';

void main() {
  test('bundles the catalog hero image', () async {
    final image = await rootBundle.load('assets/merchbox-hero.jpg');

    expect(image.lengthInBytes, greaterThan(0));
  });

  testWidgets('renders mobile navigation', (tester) async {
    await tester.pumpWidget(const MerchBoxApp());

    expect(find.text('Katalog'), findsOneWidget);
    expect(find.text('Keranjang'), findsOneWidget);
  });
}
