import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/data/models/cart_quote_model.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/checkout/views/shipping_screen.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/modules/customer/models/addresses_state.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/addresses_providers.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

class _TestAuthSessionNotifier extends AuthSessionNotifier {
  _TestAuthSessionNotifier(this._initial);
  final AuthSessionState _initial;

  @override
  AuthSessionState build() => _initial;
}

class _TestAddressesNotifier extends AddressesNotifier {
  _TestAddressesNotifier(this._initial);
  final AddressesState _initial;

  @override
  AddressesState build() => _initial;

  @override
  Future<List<ShippingAddress>> loadAddresses() async => _initial.addresses;
}

class _FakeCartRepository implements ICartRepository {
  final List<Map<String, dynamic>> quoteRequests = [];
  Future<CartQuoteModel?> Function({
    required int addressId,
    required List<Map<String, dynamic>> items,
    String? couponCode,
    String? shippingOptionId,
    String? deliveryTypeCode,
    int? deliveryTypeId,
    CancelToken? cancelToken,
  })? onQuote;

  @override
  Future<CartQuoteModel?> requestCartQuote({
    required int addressId,
    required List<Map<String, dynamic>> items,
    String? couponCode,
    String? shippingOptionId,
    String? deliveryTypeCode,
    int? deliveryTypeId,
    CancelToken? cancelToken,
  }) async {
    quoteRequests.add({
      'address_id': addressId,
      'delivery_type_id': deliveryTypeId,
      'delivery_type_code': deliveryTypeCode,
      'shipping_option_id': shippingOptionId,
    });
    return onQuote!(
      addressId: addressId,
      items: items,
      couponCode: couponCode,
      shippingOptionId: shippingOptionId,
      deliveryTypeCode: deliveryTypeCode,
      deliveryTypeId: deliveryTypeId,
      cancelToken: cancelToken,
    );
  }

  @override
  Future<Map<String, dynamic>> validateCoupon({
    required String couponCode,
    double subtotal = 0.0,
    CancelToken? cancelToken,
  }) async {
    return {'valid': false, 'message': 'disabled'};
  }
}

void main() {
  const fixedOptionJson = <String, dynamic>{
    'delivery_type_id': 20,
    'code': 'regular',
    'display_name': 'توصيل عادي',
    'name': 'توصيل عادي',
    'pricing_type': 'fixed',
    'logistic_id': 52,
    'logistic_name': 'رونقك',
    'shipping_fee_original': 1500.0,
    'shipping_discount_amount': 0.0,
    'shipping_fee_final': 1500.0,
    'formatted_fee': '1,500 ر.ي',
    'formatted_duration': '6-12 ساعة',
    'is_offer_eligible': false,
    'is_free_shipping': false,
  };

  const sampleAddress = ShippingAddress(
    id: '300',
    country: 'اليمن',
    label: 'المنزل',
    city: 'صنعاء',
    postcode: '0000',
    address: 'شارع حدة',
    phone: '777000000',
    isDefault: true,
    latitude: 15.352,
    longitude: 44.19,
  );

  const sampleProduct = HomeProductItem(
    id: '10',
    title: 'عطر فاخر',
    imageUrl: '',
    price: 10000,
    brand: 'رونقك',
    stockQty: 5,
    hasVariation: false,
  );

  test(
    '1. CartQuoteModel.activeDeliveryOption returns null when selected_delivery_type is null',
    () {
      final model = CartQuoteModel.fromJson({
        'currency': 'YER',
        'currency_symbol': 'ر.ي',
        'is_serviceable': false,
        'delivery_coverage_type': 'custom_coordination',
        'address_id': 300,
        'gross_subtotal': 10000,
        'subtotal': 10000,
        'product_discount_total': 0,
        'net_subtotal': 10000,
        'coupon_discount_total': 0,
        'shipping_fee': 0,
        'grand_total': 10000,
        'delivery_options': [fixedOptionJson],
        'selected_delivery_type': null,
      });

      expect(model.deliveryOptions, hasLength(1));
      expect(model.selectedDeliveryType, isNull);
      expect(model.activeDeliveryOption, isNull);
    },
  );

  testWidgets(
    '2-5. ShippingScreen does not auto-select fixed on custom_coordination, keeps fixed visible, does not show 1500 as confirmed shipping, and manual tap sends fixed id',
    (tester) async {
      final cartRepo = _FakeCartRepository()
        ..onQuote = ({
          required int addressId,
          required List<Map<String, dynamic>> items,
          String? couponCode,
          String? shippingOptionId,
          String? deliveryTypeCode,
          int? deliveryTypeId,
          CancelToken? cancelToken,
        }) async {
          if (deliveryTypeId == 20) {
            return CartQuoteModel.fromJson({
              'currency': 'YER',
              'currency_symbol': 'ر.ي',
              'is_serviceable': true,
              'delivery_coverage_type': 'standard',
              'address_id': addressId,
              'gross_subtotal': 10000,
              'subtotal': 10000,
              'product_discount_total': 0,
              'net_subtotal': 10000,
              'coupon_discount_total': 0,
              'shipping_fee': 1500,
              'grand_total': 11500,
              'delivery_options': [fixedOptionJson],
              'selected_delivery_type': fixedOptionJson,
            });
          }
          return CartQuoteModel.fromJson({
            'currency': 'YER',
            'currency_symbol': 'ر.ي',
            'is_serviceable': false,
            'delivery_coverage_type': 'custom_coordination',
            'address_id': addressId,
            'gross_subtotal': 10000,
            'subtotal': 10000,
            'product_discount_total': 0,
            'net_subtotal': 10000,
            'coupon_discount_total': 0,
            'shipping_fee': 0,
            'grand_total': 10000,
            'delivery_options': [fixedOptionJson],
            'selected_delivery_type': null,
          });
        };

      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith(
            () => _TestAuthSessionNotifier(
              const AuthSessionState(
                status: AuthSessionStatus.authenticated,
                token: 'test-token',
                customer: CustomerModel(
                  id: 1,
                  fullName: 'Test Customer',
                  email: 'test@example.com',
                  mobile: '777000000',
                ),
              ),
            ),
          ),
          addressesProvider.overrideWith(
            () => _TestAddressesNotifier(
              const AddressesState(
                addresses: [sampleAddress],
                selectedAddressId: '300',
              ),
            ),
          ),
          cartRepositoryProvider.overrideWithValue(cartRepo),
        ],
      );
      addTearDown(container.dispose);

      tester.view.physicalSize = const Size(480, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      container
          .read(cartProvider.notifier)
          .addToCart(sampleProduct, quantity: 1, productVariationId: 101);
      await container
          .read(cartQuoteProvider.notifier)
          .ensureFreshQuote(addressId: 300);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            locale: Locale('ar', 'YE'),
            home: ShippingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1) لم يُرسل أي delivery_type_id تلقائياً، والاختيار النشط null
      expect(cartRepo.quoteRequests, isNotEmpty);
      expect(cartRepo.quoteRequests.last['delivery_type_id'], isNull);
      expect(container.read(cartQuoteProvider).selectedDeliveryType, isNull);
      expect(container.read(cartQuoteProvider).shippingFee, 0.0);

      // 2) رسالة التنسيق الخاص ظاهرة، ولا تعرض 1500 كرسوم شحن مؤكدة
      expect(find.text('صافي المنتجات مؤقتاً'), findsOneWidget);
      expect(find.text('يحدَّد بعد تواصل الإدارة معك'), findsOneWidget);

      // 3) عند وجود نوع واحد فقط للشركة: تظهر بطاقة الشركة (رونقك) دون قائمة الأنواع وقابلة للاختيار يدوياً
      expect(find.text('رونقك'), findsOneWidget);
      expect(find.text('توصيل عادي'), findsNothing);
      await tester.tap(find.text('رونقك'));
      await tester.pumpAndSettle();

      // 4) الضغط على خيار fixed يرسل معرفه (20) للخادم ويؤكد رسوم 1500
      expect(cartRepo.quoteRequests.last['delivery_type_id'], 20);
      expect(
        container.read(cartQuoteProvider).selectedDeliveryType?.deliveryTypeId,
        20,
      );
      expect(container.read(cartQuoteProvider).isCustomCoordination, isFalse);
      expect(container.read(cartQuoteProvider).shippingFee, 1500.0);
    },
  );
}
