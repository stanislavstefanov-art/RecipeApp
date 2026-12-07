import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/recipes/data/recipe_images.dart';
import 'package:recipes_flutter/features/recipes/providers/recipe_edit_providers.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_detail_screen.dart';

import '../../support/edit_harness.dart';
import '../../support/recipe_fixtures.dart';

class FakePicker implements ImagePickerPort {
  PickedImage? next = PickedImage(bytes: Uint8List.fromList([1, 2, 3]), filename: 'cake.jpg', contentType: 'image/jpeg');
  final List<ImageOrigin> asked = [];

  @override
  Future<PickedImage?> pick(ImageOrigin origin) async {
    asked.add(origin);
    return next;
  }
}

class FakeImageService implements RecipeImageService {
  final List<String> uploads = [];
  final List<String> removals = [];
  Object? failure;
  String url = 'https://cdn.example/new.jpg';

  @override
  Future<String> upload(String recipeId, PickedImage image) async {
    if (failure != null) throw failure!;
    uploads.add('$recipeId:${image.filename}:${image.contentType}');
    return url;
  }

  @override
  Future<void> remove(String recipeId) async {
    if (failure != null) throw failure!;
    removals.add(recipeId);
  }
}

void main() {
  late EditHarness h;
  late FakePicker picker;
  late FakeImageService service;

  setUp(() async {
    h = EditHarness.create();
    picker = FakePicker();
    service = FakeImageService();
    await h.repo.applyPull(upserts: [recipeDto(id: 'r1', name: 'Soup')], removeIds: {});
  });
  tearDown(() => h.dispose());

  final routes = [
    GoRoute(path: '/recipes/:id', builder: (_, s) => RecipeDetailScreen(recipeId: s.pathParameters['id']!)),
  ];

  Future<void> open(WidgetTester tester, {String id = 'r1'}) => pumpRouted(
        tester,
        routes,
        '/recipes/$id',
        [
          ...h.overrides,
          outboxRepositoryProvider.overrideWithValue(h.outbox),
          imagePickerProvider.overrideWithValue(picker),
          recipeImageServiceProvider.overrideWithValue(service),
        ],
      );

  Future<void> choose(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(const Key('photo-change')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('adding a photo uploads it and stores the new URL locally', (tester) async {
    await open(tester);
    expect(find.text('Add photo'), findsOneWidget);
    expect(find.byKey(const Key('photo-remove')), findsNothing);

    await choose(tester, 'photo-gallery');

    expect(picker.asked, [ImageOrigin.gallery]);
    expect(service.uploads, ['r1:cake.jpg:image/jpeg']);
    expect((await h.repo.watchDetail('r1').first)!.recipe.imageUrl, 'https://cdn.example/new.jpg');
    expect(find.text('Change photo'), findsOneWidget);
    expect(find.byKey(const Key('photo-remove')), findsOneWidget);
    await unmountAll(tester);
  });

  testWidgets('the camera option asks the picker for the camera', (tester) async {
    await open(tester);

    await choose(tester, 'photo-camera');

    expect(picker.asked, [ImageOrigin.camera]);
    await unmountAll(tester);
  });

  testWidgets('backing out of the picker changes nothing', (tester) async {
    picker.next = null;
    await open(tester);

    await choose(tester, 'photo-gallery');

    expect(service.uploads, isEmpty);
    expect((await h.repo.watchDetail('r1').first)!.recipe.imageUrl, isNull);
    await unmountAll(tester);
  });

  testWidgets('removing a photo removes it on the server and locally', (tester) async {
    await h.repo.setImageUrl('r1', 'https://cdn.example/old.jpg');
    await open(tester);

    await tester.tap(find.byKey(const Key('photo-remove')));
    await tester.pumpAndSettle();

    expect(service.removals, ['r1']);
    expect((await h.repo.watchDetail('r1').first)!.recipe.imageUrl, isNull);
    await unmountAll(tester);
  });

  testWidgets('offline: one plain line, nothing stored, the screen keeps working', (tester) async {
    service.failure = const NetworkException();
    await open(tester);

    await choose(tester, 'photo-gallery');

    expect(find.text('Photos need a connection. Try again when you are online.'), findsOneWidget);
    expect((await h.repo.watchDetail('r1').first)!.recipe.imageUrl, isNull);
    expect(find.byKey(const Key('photo-change')), findsOneWidget);
    await unmountAll(tester);
  });

  testWidgets('a recipe that exists only on the phone asks to sync first', (tester) async {
    final id = await h.editor.createRecipe(name: 'Draft', householdId: 'h1');
    await open(tester, id: id);

    await tester.tap(find.byKey(const Key('photo-change')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('photo-gallery')));
    await tester.pumpAndSettle();

    expect(find.text('Sync this recipe first, then add a photo.'), findsOneWidget);
    expect(picker.asked, isEmpty, reason: 'it does not even open the camera or gallery');
    expect(service.uploads, isEmpty);
    expect((await h.outbox.all()).single.type, OutboxType.createRecipe);
    await unmountAll(tester);
  });

  test('content type: only JPEG, PNG and WebP are ever sent; unknown becomes JPEG', () {
    expect(contentTypeFor('a.PNG'), 'image/png');
    expect(contentTypeFor('a.webp'), 'image/webp');
    expect(contentTypeFor('a.heic'), 'image/jpeg');
    expect(contentTypeFor('a.bin', 'image/png'), 'image/png');
    expect(contentTypeFor('a.jpg', 'image/heic'), 'image/jpeg');
  });
}
