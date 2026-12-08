import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/features/units/api/units_api.dart';
import 'package:recipes_flutter/features/units/providers/units_providers.dart';
import 'package:recipes_flutter/features/units/screens/units_screen.dart';

import '../../support/edit_harness.dart';

class _MockClient extends Mock implements ApiClient {}

class _FakeUnitsApi implements UnitsApi {
  final units = <MeasurementUnit>[
    const MeasurementUnit(id: 'u1', name: 'Gram', abbreviation: 'g'),
    const MeasurementUnit(id: 'u2', name: 'Liter', abbreviation: 'l'),
  ];
  final calls = <String>[];
  Object? failWith;

  @override
  Future<List<MeasurementUnit>> list() async {
    if (failWith != null) throw failWith!;
    return List.of(units);
  }

  @override
  Future<void> create(String name, String abbreviation) async {
    if (failWith != null) throw failWith!;
    calls.add('create $name/$abbreviation');
    units.add(MeasurementUnit(id: 'new', name: name, abbreviation: abbreviation));
  }

  @override
  Future<void> delete(String id) async {
    if (failWith != null) throw failWith!;
    calls.add('delete $id');
    units.removeWhere((u) => u.id == id);
  }
}

void main() {
  group('api', () {
    test('lists, creates and deletes on the routes the web app uses', () async {
      final client = _MockClient();
      when(() => client.getJson(any())).thenAnswer((_) async => [
            {'id': 'u1', 'name': 'Gram', 'abbreviation': 'g'},
          ]);
      when(() => client.postJson(any(), any())).thenAnswer((_) async => null);
      when(() => client.deleteJson(any())).thenAnswer((_) async => null);
      final api = HttpUnitsApi(client);

      final units = await api.list();
      await api.create('Gram', 'g');
      await api.delete('u1');

      expect((units.single.id, units.single.name, units.single.abbreviation), ('u1', 'Gram', 'g'));
      verify(() => client.getJson('/api/units')).called(1);
      verify(() => client.postJson('/api/units', {'name': 'Gram', 'abbreviation': 'g'})).called(1);
      verify(() => client.deleteJson('/api/units/u1')).called(1);
    });
  });

  group('screen', () {
    late _FakeUnitsApi api;
    final routes = [GoRoute(path: '/units', builder: (_, _) => const UnitsScreen())];

    setUp(() => api = _FakeUnitsApi());

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpRouted(tester, routes, '/units', [unitsApiProvider.overrideWithValue(api)]);
    }

    testWidgets('shows the units with their short names', (tester) async {
      await open(tester);

      expect(find.descendant(of: find.byKey(const Key('unit-u1')), matching: find.text('Gram')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('unit-u1')), matching: find.text('g')), findsOneWidget);
      expect(find.byKey(const Key('unit-u2')), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('add stays off until both fields are filled, then adds and shows the new unit', (tester) async {
      await open(tester);
      expect(tester.widget<FilledButton>(find.byKey(const Key('unit-add'))).onPressed, isNull);

      await tester.enterText(find.byKey(const Key('unit-name')), '  Pinch ');
      await tester.pump();
      expect(tester.widget<FilledButton>(find.byKey(const Key('unit-add'))).onPressed, isNull);
      await tester.enterText(find.byKey(const Key('unit-abbreviation')), 'pn');
      await tester.pump();
      await tester.tap(find.byKey(const Key('unit-add')));
      await tester.pumpAndSettle();

      expect(api.calls, ['create Pinch/pn']);
      expect(find.byKey(const Key('unit-new')), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const Key('unit-name'))).controller!.text, isEmpty);
      await unmountAll(tester);
    });

    testWidgets('delete asks first, then removes the unit', (tester) async {
      await open(tester);

      await tester.tap(find.byKey(const Key('unit-delete-u2')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Liter'), findsWidgets);
      await tester.tap(find.byKey(const Key('unit-delete-confirm')));
      await tester.pumpAndSettle();

      expect(api.calls, ['delete u2']);
      expect(find.byKey(const Key('unit-u2')), findsNothing);
      await unmountAll(tester);
    });

    testWidgets('cancelling the delete changes nothing', (tester) async {
      await open(tester);

      await tester.tap(find.byKey(const Key('unit-delete-u1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(api.calls, isEmpty);
      expect(find.byKey(const Key('unit-u1')), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('offline: one error line and a retry that works once back online', (tester) async {
      api.failWith = const NetworkException();
      await open(tester);

      expect(find.byKey(const Key('units-retry')), findsOneWidget);
      expect(find.byKey(const Key('unit-u1')), findsNothing);

      api.failWith = null;
      await tester.tap(find.byKey(const Key('units-retry')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('unit-u1')), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('a refused add (duplicate short name) shows the server message and keeps what was typed', (tester) async {
      await open(tester);
      await tester.enterText(find.byKey(const Key('unit-name')), 'Gram 2');
      await tester.enterText(find.byKey(const Key('unit-abbreviation')), 'g');
      await tester.pump();
      api.failWith = const ApiProblemException(statusCode: 409, detail: 'A unit with abbreviation g already exists.');

      await tester.tap(find.byKey(const Key('unit-add')));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const Key('unit-name'))).controller!.text, 'Gram 2');
      await unmountAll(tester);
    });
  });
}
