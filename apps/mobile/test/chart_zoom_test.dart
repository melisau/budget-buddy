import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/chart_zoom.dart';
import 'package:budgetbuddy/features/overview.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr'));

  final days = [
    for (var d = 1; d <= 31; d++)
      {
        'date': '2026-12-${'$d'.padLeft(2, '0')}',
        'income': d == 1 ? 42000 : 0,
        'expense': d <= 20 ? d * 100 : 0,
        'count': d <= 20 ? 2 : 0,
      },
  ];

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(brightness),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: CashFlowChart(days, daily: true, note: 'Bu ay, gün gün'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inZoom(Finder finder) =>
      find.descendant(of: find.byType(ChartZoomScreen), matching: finder);

  LineChartData shown(WidgetTester tester) =>
      tester.widget<LineChart>(inZoom(find.byType(LineChart))).data;

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.open_in_full));
    await tester.pumpAndSettle();
    expect(find.byType(ChartZoomScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  }

  testWidgets('the button opens the chart full screen on the latest amounts', (
    tester,
  ) async {
    await pump(tester);
    await open(tester);
    expect(find.text('Nakit akışı'), findsOneWidget);
    expect(find.text('20 Aralık'), findsOneWidget);
    expect(inZoom(find.text('₺2.000,00')), findsOneWidget);
    expect(inZoom(find.text('-₺2.000,00')), findsOneWidget);

    await tester.tap(inZoom(find.byIcon(Icons.chevron_left)));
    await tester.pumpAndSettle();
    expect(find.text('19 Aralık'), findsOneWidget);
  });

  testWidgets("the phone's back button closes it", (tester) async {
    await pump(tester);
    await open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ChartZoomScreen), findsNothing);
    expect(find.byType(CashFlowChart), findsOneWidget);
  });

  testWidgets('two fingers zoom, one finger moves, and a tap picks a day', (
    tester,
  ) async {
    await pump(tester);
    await open(tester);
    expect(shown(tester).maxX - shown(tester).minX, 31);

    final center = tester.getCenter(inZoom(find.byType(LineChart)));
    final a = await tester.startGesture(center - const Offset(30, 0));
    final b = await tester.startGesture(center + const Offset(30, 0));
    for (var i = 0; i < 6; i++) {
      await a.moveBy(const Offset(-15, 0));
      await b.moveBy(const Offset(15, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    final zoomed = shown(tester);
    expect(zoomed.maxX - zoomed.minX, lessThan(16));
    expect(tester.takeException(), isNull);

    await tester.dragFrom(center, const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(shown(tester).minX, lessThan(zoomed.minX));

    await tester.tapAt(center);
    await tester.pumpAndSettle();
    final line = shown(tester).extraLinesData.verticalLines.single;
    expect(line.x, greaterThan(shown(tester).minX));
    expect(line.x, lessThan(shown(tester).maxX));

    await tester.tap(find.text('Tümünü göster'));
    await tester.pumpAndSettle();
    expect(shown(tester).maxX - shown(tester).minX, 31);
  });

  testWidgets('quiet days get the full height once the big one is off screen', (
    tester,
  ) async {
    await pump(tester);
    await open(tester);
    // The salary on the 1st compresses the axis: 42.000 sits below 5.
    expect(shown(tester).maxY, 5);
    expect(inZoom(find.textContaining('ölçek sıkıştırıldı')), findsOneWidget);
    await tester.tap(inZoom(find.byIcon(Icons.add)));
    await tester.tap(inZoom(find.byIcon(Icons.add)));
    await tester.pumpAndSettle();
    expect(shown(tester).minX, greaterThan(0));
    expect(shown(tester).maxY, 2000);
    expect(inZoom(find.textContaining('ölçek sıkıştırıldı')), findsNothing);
  });

  testWidgets('spreading two fingers on the small chart opens it', (
    tester,
  ) async {
    await pump(tester);
    final center = tester.getCenter(find.byType(LineChart));
    final a = await tester.startGesture(center - const Offset(20, 0));
    final b = await tester.startGesture(center + const Offset(20, 0));
    await b.moveBy(const Offset(40, 0));
    await tester.pump();
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(find.byType(ChartZoomScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a phone turns on its side for it, a tablet does not', (
    tester,
  ) async {
    final asked = <List<Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          asked.add(call.arguments as List<Object?>);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pump(tester);
    await open(tester);
    expect(asked, [
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
    ]);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(asked.last, isEmpty);

    asked.clear();
    await pump(tester, size: const Size(800, 1200));
    await open(tester);
    expect(asked, isEmpty);
  });

  testWidgets('on its side the zoom buttons sit in the bar', (tester) async {
    await pump(tester, size: const Size(640, 360));
    await open(tester);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.add),
      ),
      findsOneWidget,
    );
    expect(
      tester.getSize(inZoom(find.byType(LineChart))).height,
      greaterThan(200),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('it fits a phone on its side and dark mode', (tester) async {
    await pump(tester, size: const Size(800, 360), brightness: Brightness.dark);
    await open(tester);
    expect(inZoom(find.byType(LineChart)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
