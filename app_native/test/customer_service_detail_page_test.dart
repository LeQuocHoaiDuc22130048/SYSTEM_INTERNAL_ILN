import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:system_inverter_likenew/models/service_catalog_item.dart';
import 'package:system_inverter_likenew/widgets/customer/customer_service_detail_page.dart';

void main() {
  testWidgets(
    'CustomerServiceDetailPage renders mockup structure in light and dark mode without overflow',
    (tester) async {
      bool booked = false;
      bool contacted = false;

      final service = ServiceCatalogItem.defaults.first;

      for (final brightness in [Brightness.light, Brightness.dark]) {
        booked = false;
        contacted = false;
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness, useMaterial3: true),
            home: CustomerServiceDetailPage(
              service: service,
              baseUrl: 'https://example.com',
              onBookNow: () => booked = true,
              onContactConsult: () => contacted = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Chi tiết dịch vụ'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('service_detail_hero_card')),
          findsOneWidget,
        );
        expect(find.text('Sửa chữa biến tần'), findsOneWidget);
        expect(
          find.text('Giải pháp nhanh chóng, chuyên nghiệp'),
          findsOneWidget,
        );
        expect(find.text('Kiểm tra lỗi chính xác'), findsOneWidget);
        expect(find.text('Thay thế linh kiện chính hãng'), findsOneWidget);
        expect(find.text('Bảo hành dịch vụ sau sửa chữa'), findsOneWidget);
        expect(find.text('Thời gian xử lý'), findsOneWidget);
        expect(find.text('Trong 24 - 48 giờ'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const ValueKey('service_detail_book_btn')),
        );
        await tester.tap(find.byKey(const ValueKey('service_detail_book_btn')));
        await tester.pumpAndSettle();
        expect(booked, isTrue);

        await tester.ensureVisible(
          find.byKey(const ValueKey('service_detail_contact_btn')),
        );
        await tester.tap(
          find.byKey(const ValueKey('service_detail_contact_btn')),
        );
        await tester.pumpAndSettle();
        expect(contacted, isTrue);

        expect(tester.takeException(), isNull);
      }
    },
  );

  test('ServiceCatalogItem.fromJson parses Admin API payload cleanly', () {
    final parsed = ServiceCatalogItem.fromJson({
      'id': 'svc-1',
      'code': 'solar-om',
      'title': 'Bảo trì điện mặt trời',
      'subtitle': 'Giám sát & vệ sinh định kỳ',
      'description': 'Mô tả chi tiết gói O&M',
      'highlights': ['Vệ sinh tấm pin', 'Đo kiểm inverter'],
      'processingTime': 'Trong 12 giờ',
      'iconKey': 'settings',
      'imageUrl': '/api/v1/portal/services/images/test.png',
      'primaryCtaLabel': 'Đặt lịch khảo sát',
      'secondaryCtaLabel': 'Gọi tư vấn',
      'displayOrder': 5,
      'isActive': true,
    });

    expect(parsed.code, 'solar-om');
    expect(parsed.title, 'Bảo trì điện mặt trời');
    expect(parsed.highlights, ['Vệ sinh tấm pin', 'Đo kiểm inverter']);
    expect(parsed.processingTime, 'Trong 12 giờ');
    expect(
      parsed.resolveImageUrl('https://api.example.com/'),
      'https://api.example.com/api/v1/portal/services/images/test.png',
    );
    expect(parsed.primaryCtaLabel, 'Đặt lịch khảo sát');
    expect(parsed.secondaryCtaLabel, 'Gọi tư vấn');
  });
}
