import 'package:flutter_test/flutter_test.dart';
import 'package:ui_xray/ui_xray.dart';

void main() {
  group('ProvenanceRegistry', () {
    late ProvenanceRegistry registry;

    setUp(() {
      registry = ProvenanceRegistry(
        maxEntries: 100,
        forceEnableForTesting: true,
      );
    });

    test('flattens nested maps and lists into dot/bracket paths', () {
      registry.recordResponse(
        method: 'GET',
        baseUrl: 'https://api.acme.dev',
        path: '/v1/orders',
        fullUrl: 'https://api.acme.dev/v1/orders',
        statusCode: 200,
        routeName: '/orders',
        data: <String, dynamic>{
          'data': <String, dynamic>{
            'customer': <String, dynamic>{
              'email': 'elena.rostova@acme.io',
            },
            'items': <Map<String, dynamic>>[
              <String, dynamic>{'title': 'Pro Annual Plan', 'qty': 1},
            ],
          },
        },
      );

      final List<ProvenanceMatch> emailMatches =
          registry.lookup('elena.rostova@acme.io', routeName: '/orders');
      expect(emailMatches, hasLength(1));
      expect(emailMatches.first.confidence, MatchConfidence.exact);
      expect(emailMatches.first.entry.jsonPath, 'data.customer.email');

      final List<ProvenanceMatch> itemMatches =
          registry.lookup('Pro Annual Plan', routeName: '/orders');
      expect(itemMatches, hasLength(1));
      expect(itemMatches.first.entry.jsonPath, 'data.items[0].title');
    });

    test('ranks current route and most recent endpoint first for common values',
        () {
      registry.recordResponse(
        method: 'GET',
        baseUrl: 'https://api.acme.dev',
        path: '/v1/customers',
        fullUrl: 'https://api.acme.dev/v1/customers',
        statusCode: 200,
        routeName: '/customer',
        data: <String, dynamic>{'status': 'Active'},
      );

      registry.recordResponse(
        method: 'GET',
        baseUrl: 'https://api.acme.dev',
        path: '/v1/orders',
        fullUrl: 'https://api.acme.dev/v1/orders',
        statusCode: 200,
        routeName: '/orders',
        data: <String, dynamic>{'status': 'Active'},
      );

      final List<ProvenanceMatch> customerRouteMatches =
          registry.lookup('Active', routeName: '/customer');
      expect(customerRouteMatches, hasLength(2));
      expect(customerRouteMatches.first.entry.path, '/v1/customers');

      final List<ProvenanceMatch> ordersRouteMatches =
          registry.lookup('Active', routeName: '/orders');
      expect(ordersRouteMatches.first.entry.path, '/v1/orders');
    });

    test('returns partial match for formatted currency and phone strings', () {
      registry.recordResponse(
        method: 'GET',
        baseUrl: 'https://api.acme.dev',
        path: '/v1/customers/1',
        fullUrl: 'https://api.acme.dev/v1/customers/1',
        statusCode: 200,
        routeName: '/customer',
        data: <String, dynamic>{
          'lifetimeSpend': '1249.00',
          'phone': '5550192834',
        },
      );

      final List<ProvenanceMatch> currencyMatches =
          registry.lookup('Lifetime Spend: \$1,249.00', routeName: '/customer');
      expect(currencyMatches, isNotEmpty);
      expect(currencyMatches.first.isPartial, isTrue);
      expect(currencyMatches.first.entry.jsonPath, 'lifetimeSpend');

      final List<ProvenanceMatch> phoneMatches =
          registry.lookup('(555) 019-2834', routeName: '/customer');
      expect(phoneMatches, isNotEmpty);
      expect(phoneMatches.first.isPartial, isTrue);
      expect(phoneMatches.first.entry.jsonPath, 'phone');
    });

    test('evicts oldest entries when maxEntries is exceeded', () {
      final ProvenanceRegistry smallRegistry = ProvenanceRegistry(
        maxEntries: 2,
        forceEnableForTesting: true,
      );

      smallRegistry.recordResponse(
        method: 'GET',
        baseUrl: 'https://api.acme.dev',
        path: '/v1/test',
        fullUrl: 'https://api.acme.dev/v1/test',
        statusCode: 200,
        data: <String, dynamic>{
          'first': 'alpha',
          'second': 'beta',
          'third': 'gamma',
        },
      );

      expect(smallRegistry.entryCount, 2);
      expect(smallRegistry.lookup('alpha'), isEmpty);
      expect(smallRegistry.lookup('beta'), hasLength(1));
      expect(smallRegistry.lookup('gamma'), hasLength(1));
    });

    test('recordRawJsonResponse indexes JSON string payloads with durationMs',
        () {
      registry.recordRawJsonResponse(
        method: 'post',
        url: Uri.parse('https://api.acme.dev/v2/profile'),
        statusCode: 201,
        durationMs: 142,
        routeName: '/profile',
        body: '{"user":{"handle":"@rohit"}}',
      );

      final List<ProvenanceMatch> matches =
          registry.lookup('@rohit', routeName: '/profile');
      expect(matches, hasLength(1));
      expect(matches.first.entry.method, 'POST');
      expect(matches.first.entry.baseUrl, 'https://api.acme.dev');
      expect(matches.first.entry.path, '/v2/profile');
      expect(matches.first.entry.durationMs, 142);
      expect(matches.first.entry.jsonPath, 'user.handle');
    });

    test('allowInRelease enables ProvenanceRegistry and XrayController', () {
      final ProvenanceRegistry releaseRegistry = ProvenanceRegistry(
        allowInRelease: true,
      );
      releaseRegistry.recordResponse(
        method: 'GET',
        baseUrl: 'https://api.acme.dev',
        path: '/v1/ping',
        fullUrl: 'https://api.acme.dev/v1/ping',
        statusCode: 200,
        data: <String, dynamic>{'status': 'ok'},
      );
      expect(releaseRegistry.lookup('ok'), hasLength(1));

      final XrayController releaseController = XrayController(
        allowInRelease: true,
      );
      expect(releaseController.allowInRelease, isTrue);
      releaseController.toggle();
      expect(releaseController.isActive, isTrue);

      final ProvenanceRegistry propagatedRegistry = ProvenanceRegistry();
      expect(propagatedRegistry.allowInRelease, isFalse);
      XrayDioInterceptor(
        registry: propagatedRegistry,
        allowInRelease: true,
      );
      expect(propagatedRegistry.allowInRelease, isTrue);
    });
  });
}
