import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/theme/area_style.dart';
import 'package:recipes_flutter/core/theme/area_widgets.dart';

void main() {
  Widget host(Widget child, {Brightness brightness = Brightness.light}) => MaterialApp(
        theme: ThemeData(colorSchemeSeed: Colors.green, brightness: brightness, useMaterial3: true),
        home: child,
      );

  testWidgets('the header takes the area colour, shows the title and the count', (tester) async {
    await tester.pumpWidget(host(Scaffold(
      appBar: const AreaAppBar(area: AppArea.recipes, title: 'Recipes', count: 28),
    )));

    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, areaStyles[AppArea.recipes]!.color);
    expect(find.text('Recipes'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
  });

  testWidgets('the progress bar follows the fraction and never leaves 0..1', (tester) async {
    await tester.pumpWidget(host(Scaffold(
      appBar: const AreaAppBar(area: AppArea.shopping, title: 'List', subtitle: '3 of 8 left', progress: 1.4),
    )));

    expect(tester.widget<LinearProgressIndicator>(find.byKey(const Key('area-progress'))).value, 1.0);
    expect(find.text('3 of 8 left'), findsOneWidget);
  });

  testWidgets('only odd rows are tinted, in light and in dark', (tester) async {
    for (final brightness in Brightness.values) {
      late BuildContext context;
      await tester.pumpWidget(host(Builder(builder: (c) {
        context = c;
        return const SizedBox();
      }), brightness: brightness));

      expect(zebraColor(context, AppArea.recipes, 0), isNull);
      expect(zebraColor(context, AppArea.recipes, 2), isNull);
      final tint = zebraColor(context, AppArea.recipes, 1);
      expect(tint, isNotNull);
      expect(tint, isNot(Theme.of(context).colorScheme.surface));
    }
  });

  testWidgets('a pill is as wide as its text, also as a list tile trailing', (tester) async {
    await tester.pumpWidget(host(const Scaffold(
      body: ListTile(title: Text('Milk'), trailing: AreaPill(area: AppArea.shopping, text: '2 l')),
    )));

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(AreaPill)).width, lessThan(80));
  });
}
