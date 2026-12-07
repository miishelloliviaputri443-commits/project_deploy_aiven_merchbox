import 'package:flutter/material.dart';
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

  testWidgets('shows account name and email', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AccountScreen(
          user: {
            'name': 'Ayu Merch',
            'email': 'ayu@example.com',
            'role': 'admin',
          },
          onLogout: () async => null,
          notifications: [
            {
              'productName': 'Pin MerchBox',
              'name': 'Budi',
              'email': 'budi@example.com',
              'message': 'Kapan tersedia?',
              'isRead': false,
            },
          ],
        ),
      ),
    );

    expect(find.text('Nama pengguna'), findsOneWidget);
    expect(find.text('Ayu Merch'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('ayu@example.com'), findsOneWidget);
    expect(find.text('Notifikasi admin'), findsOneWidget);
    expect(find.text('Pin MerchBox'), findsOneWidget);
    expect(find.text('Kapan tersedia?'), findsOneWidget);
    expect(find.text('Belum dibaca'), findsOneWidget);
  });
}
