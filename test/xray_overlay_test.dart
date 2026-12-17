import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_xray/ui_xray.dart';

void main() {
  group('XrayController', () {
    test('toggles active state and clears selection on deactivate', () {
      final XrayController controller = XrayController();
      expect(controller.isActive, isFalse);

      controller.toggle();
      expect(controller.isActive, isTrue);

      controller.select(
        const WidgetInspectionResult(
          boundingBox: Rect.fromLTWH(0, 0, 100, 20),
          widgetType: 'Text',
          displayValue: 'Hello',
        ),
        pinned: true,
      );
      expect(controller.selectedResult, isNotNull);
      expect(controller.isPinned, isTrue);

      controller.toggle();
      expect(controller.isActive, isFalse);
      expect(controller.selectedResult, isNull);
      expect(controller.isPinned, isFalse);
    });
  });

  group('XrayOverlay', () {
    testWidgets('toggles X-Ray mode and inspects tapped Text with provenance',
        (WidgetTester tester) async {
      final ProvenanceRegistry registry = ProvenanceRegistry(
        forceEnableForTesting: true,
      );
      registry.recordResponse(
        method: 'GET',
        baseUrl: 'https://api.acme.dev',
        path: '/v1/user',
        fullUrl: 'https://api.acme.dev/v1/user',
        statusCode: 200,
        durationMs: 85,
        routeName: '/',
        data: <String, dynamic>{'name': 'Elena Rostova'},
      );
      registry.recordResponse(
        method: 'GET',
        baseUrl: 'https://api.acme.dev',
        path: '/v1/team',
        fullUrl: 'https://api.acme.dev/v1/team',
        statusCode: 200,
        durationMs: 42,
        routeName: '/',
        data: <String, dynamic>{
          'lead': <String, dynamic>{'fullName': 'Elena Rostova'},
        },
      );

      WidgetInspectionResult? inspected;

      await tester.pumpWidget(
        MaterialApp(
          home: XrayOverlay(
            registry: registry,
            onInspect: (WidgetInspectionResult? result) {
              inspected = result;
            },
            child: const Scaffold(
              body: Center(
                child: Text('Elena Rostova'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('X-Ray'), findsOneWidget);
      await tester.tap(find.text('X-Ray'));
      await tester.pump();

      expect(find.text('X-Ray ON'), findsOneWidget);

      await tester.tap(find.text('Elena Rostova'));
      await tester.pump();

      expect(inspected, isNotNull);
      expect(inspected!.widgetType, 'Text');
      expect(inspected!.displayValue, 'Elena Rostova');
      expect(inspected!.provenanceMatches, hasLength(2));

      expect(find.text('Copy Key Path'), findsOneWidget);
      expect(find.text('Copy cURL'), findsOneWidget);
      expect(find.text('Other matches (1)'), findsOneWidget);
    });

    testWidgets('allows scrolling ListView while X-Ray mode is active',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: XrayOverlay(
            child: Scaffold(
              body: ListView.builder(
                itemCount: 40,
                itemBuilder: (BuildContext context, int index) {
                  return SizedBox(
                    height: 60,
                    child: Text('Row $index'),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('X-Ray'));
      await tester.pump();
      expect(find.text('X-Ray ON'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();

      expect(find.text('Row 0'), findsNothing);
      expect(find.text('Row 10'), findsOneWidget);
    });
  });
}
