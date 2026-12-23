import 'dart:ui' show Tristate;

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_cart/app/root_scaffold_messenger.dart';
import 'package:zero_cart/app/router.dart';
import 'package:zero_cart/core/widgets/swipe_to_remove_row.dart';
import 'package:zero_cart/data/database.dart';
import 'package:zero_cart/features/lists/lists_repository.dart';
import 'package:zero_cart/features/lists/ui/sheets/finish_list_sheet.dart';
import 'package:zero_cart/features/lists/ui/sheets/item_edit_sheet.dart';
import 'package:zero_cart/features/lists/ui/item_row.dart';
import 'package:zero_cart/features/lists/ui/list_screen.dart';
import 'package:zero_cart/features/lists/ui/sheets/list_form_sheet.dart';
import 'package:zero_cart/features/stores/stores_repository.dart';
import 'package:zero_cart/features/stores/ui/store_active_lists_section.dart';
import 'package:zero_cart/features/stores/ui/store_details_screen.dart';
import 'package:zero_cart/features/stores/ui/stores_screen.dart';

import '../../support/test_app.dart';

Future<List<String>> _activeTitlesInOrder(
  WidgetTester tester,
  TestAppHarness harness,
  String listId,
) async {
  final rows = await tester.runAsync(
    () =>
        (harness.db.select(harness.db.listItems)
              ..where((t) => t.listId.equals(listId))
              ..orderBy([
                (t) => OrderingTerm.asc(t.position),
                (t) => OrderingTerm.asc(t.createdAt),
                (t) => OrderingTerm.asc(t.id),
              ]))
            .get(),
  );
  return [
    for (final row in rows!)
      if (!row.isPurchased) row.title,
  ];
}

Future<void> _tapButton(
  WidgetTester tester,
  Key key,
  TestAppHarness harness,
) async {
  final widget = tester.widget<ButtonStyleButton>(find.byKey(key));
  widget.onPressed!.call();
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await pumpApp(tester, harness);
  await tester.pump(const Duration(milliseconds: 300));
  await pumpApp(tester, harness);
}

/// Invokes the Undo snackbar action without hit-testing (floating snackbars
/// are often off the default test surface).
Future<void> _invokeUndo(
  WidgetTester tester,
  TestAppHarness harness, {
  Duration realDelay = const Duration(milliseconds: 120),
}) async {
  final action = tester.widget<SnackBarAction>(find.byType(SnackBarAction));
  final onPressed = action.onPressed;
  expect(onPressed, isNotNull);
  await tester.runAsync(() async {
    onPressed();
    // Calling onPressed directly skips SnackBar's dismiss; close so a failed-Undo
    // snackbar waiting on [ScaffoldFeatureController.closed] can appear.
    rootScaffoldMessengerKey.currentState?.hideCurrentSnackBar();
    await Future<void>.delayed(realDelay);
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await pumpApp(tester, harness);
}

StoresRepository _stores(TestAppHarness harness) {
  return StoresRepository(
    database: harness.db,
    now: () => DateTime.utc(2026, 1, 1, 12),
    newId: () => 'store-seed',
  );
}

ListsRepository _lists(TestAppHarness harness) {
  var n = 0;
  return ListsRepository(
    database: harness.db,
    now: () => DateTime.utc(2026, 1, 1, 13, n++),
    newId: () => 'list-$n',
  );
}

Future<void> _insertItem(
  AppDatabase db, {
  required String id,
  required String listId,
  required String title,
  required bool purchased,
  required int position,
  String? description,
}) async {
  final now = DateTime.utc(2026, 1, 1, 9);
  await db
      .into(db.listItems)
      .insert(
        ListItemsCompanion.insert(
          id: id,
          listId: listId,
          title: title,
          description: Value(description),
          isPurchased: Value(purchased),
          position: position,
          createdAt: now,
          updatedAt: now,
        ),
      );
}

Future<(Store, ShoppingList)> _seedList(
  WidgetTester tester,
  TestAppHarness harness, {
  String listName = 'Weekend',
}) async {
  final store = await tester.runAsync(
    () => _stores(harness).create(name: 'Lidl', colorKey: 'lime'),
  );
  final list = await tester.runAsync(
    () => _lists(harness).create(storeId: store!.id, name: listName),
  );
  return (store!, list!);
}

Future<void> _openList(
  WidgetTester tester,
  TestAppHarness harness,
  Store store,
  ShoppingList list,
) async {
  await tester.tap(find.byKey(Key('store_row_${store.id}')));
  await pumpApp(tester, harness);
  await tester.tap(find.byKey(Key('store_list_card_${list.id}')));
  await pumpApp(tester, harness);
}

void main() {
  testWidgets('store details shows list cards with items left', (tester) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final store = await tester.runAsync(
      () => _stores(harness).create(name: 'Lidl', colorKey: 'lime'),
    );
    final list = await tester.runAsync(
      () => _lists(harness).create(storeId: store!.id, name: 'Weekend'),
    );
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'item-1',
        listId: list!.id,
        title: 'Milk',
        purchased: false,
        position: 1,
      );
      await _insertItem(
        harness.db,
        id: 'item-2',
        listId: list.id,
        title: 'Bread',
        purchased: true,
        position: 2,
      );
    });
    await pumpApp(tester, harness);

    await tester.tap(find.byKey(Key('store_row_${store!.id}')));
    await pumpApp(tester, harness);

    expect(find.byType(StoreDetailsScreen), findsOneWidget);
    expect(find.byType(StoreActiveListsSection), findsOneWidget);
    expect(find.text('Weekend'), findsOneWidget);
    expect(find.text('1 left'), findsOneWidget);
    expect(find.byKey(const Key('store_details_new_list')), findsOneWidget);

    await tester.tap(find.byKey(Key('store_list_card_${list!.id}')));
    await pumpApp(tester, harness);
    expect(find.byType(ListScreen), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('creating a list from store details opens the list screen', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final store = await tester.runAsync(
      () => _stores(harness).create(name: 'Lidl', colorKey: 'lime'),
    );
    await pumpApp(tester, harness);

    await tester.tap(find.byKey(Key('store_row_${store!.id}')));
    await pumpApp(tester, harness);

    await _tapButton(tester, const Key('store_details_new_list'), harness);
    expect(find.byType(ListFormSheet<ShoppingList>), findsOneWidget);
    expect(find.text('New list'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('list_form_name')), 'Party');
    await pumpApp(tester, harness);
    await _tapButton(tester, const Key('list_form_save'), harness);

    expect(find.byType(ListScreen), findsOneWidget);

    final lists = await tester.runAsync(
      () => harness.db.select(harness.db.shoppingLists).get(),
    );
    expect(lists, hasLength(1));
    expect(lists!.first.name, 'Party');
    expect(lists.first.archivedAt, isNull);
    expect(lists.first.storeId, store.id);

    await tester.pageBack();
    await pumpApp(tester, harness);
    expect(find.text('Party'), findsOneWidget);
    expect(find.text('0 left'), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('archived store details hide New list', (tester) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final store = await tester.runAsync(
      () => _stores(harness).create(name: 'Lidl', colorKey: 'lime'),
    );
    await tester.runAsync(() => _stores(harness).archive(store!.id));
    await pumpApp(tester, harness);

    await tester.tap(find.byKey(const Key('stores_archive')));
    await pumpApp(tester, harness);
    await tester.tap(find.byKey(Key('archived_store_row_${store!.id}')));
    await pumpApp(tester, harness);

    expect(find.byType(StoreDetailsScreen), findsOneWidget);
    expect(find.byKey(const Key('store_details_new_list')), findsNothing);
    expect(find.text('No active lists yet.'), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('list screen adds an item on Enter and keeps the add field', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    expect(find.byType(ListScreen), findsOneWidget);
    expect(find.text('Nothing here yet'), findsOneWidget);
    expect(find.byKey(const Key('list_add_title')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('list_add_title')), 'Milk');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpApp(tester, harness);

    expect(find.text('Milk'), findsWidgets);
    expect(find.byKey(const Key('list_add_title')), findsOneWidget);
    final addField = tester.widget<TextField>(
      find.byKey(const Key('list_add_title')),
    );
    expect(addField.controller?.text, isEmpty);
    expect(addField.focusNode?.hasFocus, isTrue);

    final items = await tester.runAsync(
      () => (harness.db.select(
        harness.db.listItems,
      )..where((t) => t.listId.equals(list.id))).get(),
    );
    expect(items, hasLength(1));
    expect(items!.first.title, 'Milk');
    expect(items.first.position, 1);
    await harness.dispose(tester);
  });

  testWidgets('list screen adds item on Enter from description field', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.enterText(find.byKey(const Key('list_add_title')), 'Milk');
    await tester.enterText(find.byKey(const Key('list_add_description')), '2L');
    await tester.showKeyboard(find.byKey(const Key('list_add_description')));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpApp(tester, harness);

    final items = await tester.runAsync(
      () => (harness.db.select(
        harness.db.listItems,
      )..where((t) => t.listId.equals(list.id))).get(),
    );
    expect(items, hasLength(1));
    expect(items!.first.title, 'Milk');
    expect(items.first.description, '2L');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('list_add_title')))
          .controller!
          .text,
      isEmpty,
    );
    await harness.dispose(tester);
  });

  testWidgets('checking moves item to Purchased; unchecking restores place', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'a',
        listId: list.id,
        title: 'Milk',
        purchased: false,
        position: 1,
      );
      await _insertItem(
        harness.db,
        id: 'b',
        listId: list.id,
        title: 'Bread',
        purchased: false,
        position: 2,
      );
      await _insertItem(
        harness.db,
        id: 'c',
        listId: list.id,
        title: 'Eggs',
        purchased: false,
        position: 3,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.tap(find.byKey(const Key('item_checkbox_b')));
    await pumpApp(tester, harness);

    expect(find.text('Purchased (1)'), findsOneWidget);
    expect(find.byKey(const Key('item_handle_b')), findsNothing);

    final purchased = await tester.runAsync(
      () => (harness.db.select(
        harness.db.listItems,
      )..where((t) => t.id.equals('b'))).getSingle(),
    );
    expect(purchased!.isPurchased, isTrue);
    expect(purchased.position, 2);

    await tester.tap(find.byKey(const Key('item_checkbox_b')));
    await pumpApp(tester, harness);

    final unchecked = await tester.runAsync(
      () => (harness.db.select(
        harness.db.listItems,
      )..where((t) => t.id.equals('b'))).getSingle(),
    );
    expect(unchecked!.isPurchased, isFalse);
    expect(unchecked.position, 2);
    expect(find.byKey(const Key('item_handle_b')), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('edit sheet Save updates title and description', (tester) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'milk',
        listId: list.id,
        title: 'Milk',
        description: '1L',
        purchased: false,
        position: 1,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.tap(find.byKey(const Key('item_content_milk')));
    await pumpApp(tester, harness);
    expect(find.byType(ItemEditSheet), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('item_edit_title')),
      'Oat milk',
    );
    await tester.enterText(
      find.byKey(const Key('item_edit_description')),
      '2L lactose-free',
    );
    await _tapButton(tester, const Key('item_edit_save'), harness);

    expect(find.byType(ItemEditSheet), findsNothing);
    expect(find.text('Oat milk'), findsOneWidget);
    expect(find.text('2L lactose-free'), findsOneWidget);

    final row = await tester.runAsync(
      () => (harness.db.select(
        harness.db.listItems,
      )..where((t) => t.id.equals('milk'))).getSingle(),
    );
    expect(row!.title, 'Oat milk');
    expect(row.description, '2L lactose-free');
    await harness.dispose(tester);
  });

  testWidgets('Purchased section collapses and expands', (tester) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'active',
        listId: list.id,
        title: 'Milk',
        purchased: false,
        position: 1,
      );
      await _insertItem(
        harness.db,
        id: 'done',
        listId: list.id,
        title: 'Bread',
        purchased: true,
        position: 2,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    expect(find.text('Purchased (1)'), findsOneWidget);
    expect(find.byKey(const Key('item_content_done')), findsOneWidget);

    await tester.tap(find.byKey(const Key('purchased_section_header')));
    await pumpApp(tester, harness);
    expect(find.byKey(const Key('item_content_done')), findsNothing);
    expect(find.text('Purchased (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('purchased_section_header')));
    await pumpApp(tester, harness);
    expect(find.byKey(const Key('item_content_done')), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('archive error shows snackbar', (tester) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    // Bridged streams keep the screen; closing the DB makes archive fail.
    await tester.runAsync(harness.db.close);

    final menu = tester.widget<PopupMenuButton<String>>(
      find.byKey(const Key('list_menu')),
    );
    menu.onSelected!('archive');
    await pumpApp(tester);
    expect(find.byKey(const Key('archive_list_dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('archive_list_confirm')));
    await pumpApp(tester);

    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('archive list confirms then returns to store details', (
    tester,
  ) async {
    final router = AppRouter.create(initialLocation: AppRoutes.stores);
    final harness = await pumpTestApp(tester, router: router);
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    final menu = tester.widget<PopupMenuButton<String>>(
      find.byKey(const Key('list_menu')),
    );
    menu.onSelected!('archive');
    await pumpApp(tester, harness);
    expect(find.byKey(const Key('archive_list_dialog')), findsOneWidget);
    expect(find.text('Archive list?'), findsOneWidget);

    await _tapButton(tester, const Key('archive_list_confirm'), harness);
    expect(find.byType(ListScreen), findsNothing);
    expect(find.byType(StoreDetailsScreen), findsOneWidget);
    expect(find.text(store.name), findsWidgets);

    // go(storeDetails) alone drops the Stores shell; back must still work.
    expect(router.canPop(), isTrue);
    router.pop();
    await pumpApp(tester, harness);
    expect(find.byType(StoreDetailsScreen), findsNothing);
    expect(find.byType(StoresScreen), findsOneWidget);
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      AppRoutes.stores,
    );

    final row = await tester.runAsync(
      () => harness.db.select(harness.db.shoppingLists).getSingle(),
    );
    expect(row!.archivedAt, isNotNull);
    await harness.dispose(tester);
  });

  testWidgets('archived list hides the add row', (tester) async {
    const listId = 'archived-list';
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(
        initialLocation: AppRoutes.listDetailsLocation(listId),
      ),
    );
    await tester.runAsync(() async {
      final store = await _stores(harness)
          .create(name: 'Lidl', colorKey: 'lime');
      await harness.db
          .into(harness.db.shoppingLists)
          .insert(
            ShoppingListsCompanion.insert(
              id: listId,
              storeId: store.id,
              name: 'Weekend',
              archivedAt: Value(DateTime.utc(2026, 1, 1, 14)),
              archiveReason: const Value('manual'),
              createdAt: DateTime.utc(2026, 1, 1, 13),
              updatedAt: DateTime.utc(2026, 1, 1, 14),
            ),
          );
      await _insertItem(
        harness.db,
        id: 'milk',
        listId: listId,
        title: 'Milk',
        purchased: false,
        position: 1,
      );
    });
    await pumpApp(tester, harness);

    expect(find.byType(ListScreen), findsOneWidget);
    expect(find.text('Weekend'), findsOneWidget);
    expect(find.byKey(const Key('list_add_title')), findsNothing);
    expect(find.byKey(const Key('list_add_composer')), findsNothing);
    expect(find.byKey(const Key('item_checkbox_milk')), findsNothing);
    expect(find.byKey(const Key('item_handle_milk')), findsNothing);
    expect(find.byKey(const Key('list_menu')), findsNothing);
    expect(find.byKey(const Key('list_finish')), findsNothing);
    expect(find.byKey(const Key('list_status_tag')), findsOneWidget);
    expect(find.text('Archived'), findsOneWidget);
    expect(find.byKey(const Key('list_details_restore')), findsOneWidget);
    await tester.tap(find.byKey(const Key('item_content_milk')));
    await pumpApp(tester, harness);
    expect(find.text('Edit'), findsNothing);
    await harness.dispose(tester);
  });

  testWidgets('drag handle moves an active item and leaves purchased fixed', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'a',
        listId: list.id,
        title: 'Alpha',
        purchased: false,
        position: 1,
      );
      await _insertItem(
        harness.db,
        id: 'b',
        listId: list.id,
        title: 'Bravo',
        purchased: false,
        position: 2,
      );
      await _insertItem(
        harness.db,
        id: 'c',
        listId: list.id,
        title: 'Charlie',
        purchased: false,
        position: 3,
      );
      await _insertItem(
        harness.db,
        id: 'p',
        listId: list.id,
        title: 'Purchased',
        purchased: true,
        position: 4,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.drag(
      find.byKey(const Key('item_handle_c')),
      const Offset(0, -320),
    );
    await tester.pumpAndSettle();
    await pumpApp(tester, harness);

    final afterDrag = await _activeTitlesInOrder(tester, harness, list.id);
    expect(afterDrag, ['Charlie', 'Alpha', 'Bravo']);
    expect(find.byKey(const Key('item_handle_p')), findsNothing);

    final purchasedPos = await tester.runAsync(
      () => (harness.db.select(
        harness.db.listItems,
      )..where((t) => t.id.equals('p'))).getSingle(),
    );
    expect(purchasedPos!.position, 4);

    await pumpApp(tester, harness);
    expect(await _activeTitlesInOrder(tester, harness, list.id), afterDrag);
    await harness.dispose(tester);
  });

  testWidgets('Move up and Move down cover top middle and bottom slots', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      final harness = await pumpTestApp(
        tester,
        router: AppRouter.create(initialLocation: AppRoutes.stores),
      );
      final (store, list) = await _seedList(tester, harness);
      await tester.runAsync(() async {
        await _insertItem(
          harness.db,
          id: 'a',
          listId: list.id,
          title: 'Alpha',
          purchased: false,
          position: 1,
        );
        await _insertItem(
          harness.db,
          id: 'b',
          listId: list.id,
          title: 'Bravo',
          purchased: false,
          position: 2,
        );
        await _insertItem(
          harness.db,
          id: 'c',
          listId: list.id,
          title: 'Charlie',
          purchased: false,
          position: 3,
        );
      });
      await pumpApp(tester, harness);
      await _openList(tester, harness, store, list);

      List<String?> actionLabels(SemanticsNode node) => [
        for (final id
            in node.getSemanticsData().customSemanticsActionIds ??
                const <int>[])
          CustomSemanticsAction.getAction(id)?.label,
      ];

      Future<void> performMove(Finder rowFinder, String label) async {
        final node = tester.getSemantics(rowFinder);
        final actionId = CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: label),
        );
        node.owner!.performAction(
          node.id,
          SemanticsAction.customAction,
          actionId,
        );
        await pumpApp(tester, harness);
      }

      final firstRow = tester.getSemantics(find.byType(ItemRow).at(0));
      expect(actionLabels(firstRow), isNot(contains('Move up')));
      expect(actionLabels(firstRow), contains('Move down'));

      final lastRow = tester.getSemantics(find.byType(ItemRow).at(2));
      expect(actionLabels(lastRow), contains('Move up'));
      expect(actionLabels(lastRow), isNot(contains('Move down')));

      await performMove(find.byType(ItemRow).at(2), 'Move up');
      await performMove(find.byType(ItemRow).at(1), 'Move up');
      expect(await _activeTitlesInOrder(tester, harness, list.id), [
        'Charlie',
        'Alpha',
        'Bravo',
      ]);

      await performMove(find.byType(ItemRow).at(0), 'Move down');
      expect(await _activeTitlesInOrder(tester, harness, list.id), [
        'Alpha',
        'Charlie',
        'Bravo',
      ]);

      await performMove(find.byType(ItemRow).at(1), 'Move down');
      expect(await _activeTitlesInOrder(tester, harness, list.id), [
        'Alpha',
        'Bravo',
        'Charlie',
      ]);
      await harness.dispose(tester);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('edit Remove shows snackbar; Undo restores the row', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'butter',
        listId: list.id,
        title: 'Butter',
        description: 'salted',
        purchased: false,
        position: 1,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.tap(find.byKey(const Key('item_content_butter')));
    await pumpApp(tester, harness);
    await _tapButton(tester, const Key('item_edit_remove'), harness);

    expect(find.text('Butter'), findsNothing);
    expect(find.text('Removed Butter'), findsOneWidget);
    final afterRemove = await tester.runAsync(
      () => harness.db.select(harness.db.listItems).get(),
    );
    expect(afterRemove, isEmpty);

    await _invokeUndo(tester, harness);
    expect(find.text('Butter'), findsOneWidget);
    final afterUndo = await tester.runAsync(
      () => (harness.db.select(
        harness.db.listItems,
      )..where((t) => t.id.equals('butter'))).getSingle(),
    );
    expect(afterUndo!.title, 'Butter');
    expect(afterUndo.description, 'salted');
    expect(afterUndo.position, 1);
    await harness.dispose(tester);
  });

  testWidgets('semantic Remove on active and purchased rows with Undo', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      final harness = await pumpTestApp(
        tester,
        router: AppRouter.create(initialLocation: AppRoutes.stores),
      );
      final (store, list) = await _seedList(tester, harness);
      await tester.runAsync(() async {
        await _insertItem(
          harness.db,
          id: 'milk',
          listId: list.id,
          title: 'Milk',
          purchased: false,
          position: 1,
        );
        await _insertItem(
          harness.db,
          id: 'bread',
          listId: list.id,
          title: 'Bread',
          purchased: true,
          position: 2,
        );
      });
      await pumpApp(tester, harness);
      await _openList(tester, harness, store, list);

      expect(find.byType(SwipeToRemoveRow), findsNWidgets(2));
      expect(find.byType(Dismissible), findsNWidgets(2));

      Future<void> semanticRemove(Finder swipeRow) async {
        final semantics = tester.getSemantics(swipeRow);
        final labels = [
          for (final id
              in semantics.getSemanticsData().customSemanticsActionIds ??
                  const <int>[])
            CustomSemanticsAction.getAction(id)?.label,
        ];
        expect(labels, contains('Remove'));
        final actionId = CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Remove'),
        );
        semantics.owner!.performAction(
          semantics.id,
          SemanticsAction.customAction,
          actionId,
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await pumpApp(tester, harness);
      }

      await semanticRemove(find.byType(SwipeToRemoveRow).first);
      expect(find.text('Milk'), findsNothing);
      expect(find.text('Removed Milk'), findsOneWidget);
      await _invokeUndo(tester, harness);
      expect(find.text('Milk'), findsOneWidget);

      await semanticRemove(find.byType(SwipeToRemoveRow).last);
      expect(find.text('Bread'), findsNothing);
      final remaining = await tester.runAsync(
        () => harness.db.select(harness.db.listItems).get(),
      );
      expect(remaining!.map((r) => r.id), ['milk']);
      await harness.dispose(tester);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('second removal finalizes the first Undo snackbar', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'a',
        listId: list.id,
        title: 'Alpha',
        purchased: false,
        position: 1,
      );
      await _insertItem(
        harness.db,
        id: 'b',
        listId: list.id,
        title: 'Bravo',
        purchased: false,
        position: 2,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.tap(find.byKey(const Key('item_content_a')));
    await pumpApp(tester, harness);
    await _tapButton(tester, const Key('item_edit_remove'), harness);
    expect(find.text('Removed Alpha'), findsOneWidget);

    await tester.tap(find.byKey(const Key('item_content_b')));
    await pumpApp(tester, harness);
    await _tapButton(tester, const Key('item_edit_remove'), harness);
    expect(find.text('Removed Bravo'), findsOneWidget);
    expect(find.text('Removed Alpha'), findsNothing);

    rootScaffoldMessengerKey.currentState?.hideCurrentSnackBar();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await pumpApp(tester, harness);

    final remaining = await tester.runAsync(
      () => harness.db.select(harness.db.listItems).get(),
    );
    expect(remaining, isEmpty);
    await harness.dispose(tester);
  });

  testWidgets('Undo works after navigating away from the list', (tester) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'eggs',
        listId: list.id,
        title: 'Eggs',
        purchased: true,
        position: 1,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.tap(find.byKey(const Key('item_content_eggs')));
    await pumpApp(tester, harness);
    await _tapButton(tester, const Key('item_edit_remove'), harness);
    expect(find.text('Removed Eggs'), findsOneWidget);

    await tester.pageBack();
    await pumpApp(tester, harness);
    expect(find.byType(ListScreen), findsNothing);
    expect(find.text('Removed Eggs'), findsOneWidget);

    await _invokeUndo(tester, harness);

    final restored = await tester.runAsync(
      () => (harness.db.select(
        harness.db.listItems,
      )..where((t) => t.id.equals('eggs'))).getSingleOrNull(),
    );
    expect(restored, isNotNull);
    expect(restored!.isPurchased, isTrue);
    await harness.dispose(tester);
  });

  testWidgets('failed Undo after archive shows messageFor immediately', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'jam',
        listId: list.id,
        title: 'Jam',
        purchased: false,
        position: 1,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.tap(find.byKey(const Key('item_content_jam')));
    await pumpApp(tester, harness);
    await _tapButton(tester, const Key('item_edit_remove'), harness);
    expect(find.text('Removed Jam'), findsOneWidget);

    await tester.runAsync(() => _lists(harness).archive(list.id));
    final archived = await tester.runAsync(
      () => (harness.db.select(
        harness.db.shoppingLists,
      )..where((t) => t.id.equals(list.id))).getSingle(),
    );
    expect(archived!.archivedAt, isNotNull);
    await pumpApp(tester, harness);
    expect(find.text('Removed Jam'), findsOneWidget);
    expect(find.byType(SnackBarAction), findsOneWidget);

    final action = tester.widget<SnackBarAction>(find.byType(SnackBarAction));
    final onPressed = action.onPressed;
    expect(onPressed, isNotNull);
    onPressed();
    // AppMessenger.undo replaces Removed immediately with messageFor.
    var sawFailure = false;
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await pumpApp(tester, harness);
      if (find
          .text('This list is no longer available.')
          .evaluate()
          .isNotEmpty) {
        sawFailure = true;
        break;
      }
    }
    expect(sawFailure, isTrue, reason: 'failed-Undo snackbar never appeared');
    expect(find.text('Removed Jam'), findsNothing);

    final rows = await tester.runAsync(
      () => harness.db.select(harness.db.listItems).get(),
    );
    expect(
      rows,
      isEmpty,
      reason: 'Undo must not re-insert into an archived list',
    );
    await harness.dispose(tester);
  });

  testWidgets('Finish with leftovers opens sheet; carry creates new list', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'milk',
        listId: list.id,
        title: 'Milk',
        purchased: false,
        position: 1,
      );
      await _insertItem(
        harness.db,
        id: 'bread',
        listId: list.id,
        title: 'Bread',
        purchased: true,
        position: 2,
      );
      await _insertItem(
        harness.db,
        id: 'eggs',
        listId: list.id,
        title: 'Eggs',
        purchased: false,
        position: 3,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await _tapButton(tester, const Key('list_finish'), harness);
    expect(find.byType(FinishListSheet), findsOneWidget);
    expect(find.byKey(const Key('finish_left_count')), findsOneWidget);
    expect(find.text('2 items left unpurchased'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('finish_leftovers_name')))
          .controller!
          .text,
      'Leftovers: Weekend',
    );

    await _tapButton(tester, const Key('finish_carry_forward'), harness);
    expect(find.byType(FinishListSheet), findsNothing);
    expect(find.byType(StoreDetailsScreen), findsOneWidget);

    final lists = await tester.runAsync(
      () => harness.db.select(harness.db.shoppingLists).get(),
    );
    final archived = lists!.singleWhere((row) => row.id == list.id);
    expect(archived.archivedAt, isNotNull);
    expect(archived.archiveReason, ListsRepository.archiveReasonFinished);
    final leftovers = lists.singleWhere((row) => row.id != list.id);
    expect(leftovers.name, 'Leftovers: Weekend');
    expect(leftovers.archivedAt, isNull);
    expect(find.text('Leftovers: Weekend'), findsOneWidget);

    final carried = await _activeTitlesInOrder(tester, harness, leftovers.id);
    expect(carried, ['Milk', 'Eggs']);
    await harness.dispose(tester);
  });

  testWidgets('Finish sheet archive without carrying archives only', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'milk',
        listId: list.id,
        title: 'Milk',
        purchased: false,
        position: 1,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await _tapButton(tester, const Key('list_finish'), harness);
    expect(find.byType(FinishListSheet), findsOneWidget);
    await _tapButton(tester, const Key('finish_archive_without'), harness);

    expect(find.byType(FinishListSheet), findsNothing);
    expect(find.byType(StoreDetailsScreen), findsOneWidget);
    expect(find.text('List finished'), findsNothing);

    final lists = await tester.runAsync(
      () => harness.db.select(harness.db.shoppingLists).get(),
    );
    expect(lists, hasLength(1));
    expect(lists!.single.archivedAt, isNotNull);
    expect(lists.single.archiveReason, ListsRepository.archiveReasonFinished);
    await harness.dispose(tester);
  });

  testWidgets('Finish with no leftovers archives and Undo restores', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'jam',
        listId: list.id,
        title: 'Jam',
        purchased: true,
        position: 1,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await _tapButton(tester, const Key('list_finish'), harness);
    expect(find.byType(FinishListSheet), findsNothing);
    expect(find.byType(StoreDetailsScreen), findsOneWidget);
    expect(find.text('List finished'), findsOneWidget);

    var row = await tester.runAsync(
      () => (harness.db.select(
        harness.db.shoppingLists,
      )..where((t) => t.id.equals(list.id))).getSingle(),
    );
    expect(row!.archivedAt, isNotNull);

    await _invokeUndo(tester, harness);
    row = await tester.runAsync(
      () => (harness.db.select(
        harness.db.shoppingLists,
      )..where((t) => t.id.equals(list.id))).getSingle(),
    );
    expect(row!.archivedAt, isNull);
    await harness.dispose(tester);
  });

  testWidgets('empty list Finish archives with Undo', (tester) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await _tapButton(tester, const Key('list_finish'), harness);
    expect(find.byType(FinishListSheet), findsNothing);
    expect(find.text('List finished'), findsOneWidget);
    expect(find.byType(StoreDetailsScreen), findsOneWidget);

    final row = await tester.runAsync(
      () => (harness.db.select(
        harness.db.shoppingLists,
      )..where((t) => t.id.equals(list.id))).getSingle(),
    );
    expect(row!.archivedAt, isNotNull);
    await harness.dispose(tester);
  });

  testWidgets('Restore on archived list returns it to active', (tester) async {
    const listId = 'archived-restore-list';
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(
        initialLocation: AppRoutes.listDetailsLocation(listId),
      ),
    );
    await tester.runAsync(() async {
      final store = await _stores(harness)
          .create(name: 'Lidl', colorKey: 'lime');
      await harness.db
          .into(harness.db.shoppingLists)
          .insert(
            ShoppingListsCompanion.insert(
              id: listId,
              storeId: store.id,
              name: 'Weekend',
              archivedAt: Value(DateTime.utc(2026, 1, 1, 14)),
              archiveReason: const Value('finished'),
              createdAt: DateTime.utc(2026, 1, 1, 13),
              updatedAt: DateTime.utc(2026, 1, 1, 14),
            ),
          );
    });
    await pumpApp(tester, harness);

    expect(find.byKey(const Key('list_details_restore')), findsOneWidget);
    expect(find.byKey(const Key('list_finish')), findsNothing);
    await _tapButton(tester, const Key('list_details_restore'), harness);

    final row = await tester.runAsync(
      () => (harness.db.select(
        harness.db.shoppingLists,
      )..where((t) => t.id.equals(listId))).getSingle(),
    );
    expect(row!.archivedAt, isNull);
    expect(find.byKey(const Key('list_details_restore')), findsNothing);
    expect(find.byKey(const Key('list_finish')), findsOneWidget);
    expect(find.byKey(const Key('list_add_title')), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('empty or whitespace name keeps add disabled and adds nothing', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    final button = find.byKey(const Key('list_add_button'));
    expect(
      tester
          .widget<InkWell>(
            find.descendant(of: button, matching: find.byType(InkWell)),
          )
          .onTap,
      isNull,
    );

    await tester.enterText(find.byKey(const Key('list_add_title')), '   ');
    await tester.pump();
    expect(
      tester
          .widget<InkWell>(
            find.descendant(of: button, matching: find.byType(InkWell)),
          )
          .onTap,
      isNull,
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpApp(tester, harness);

    final items = await tester.runAsync(
      () => harness.db.select(harness.db.listItems).get(),
    );
    expect(items, isEmpty);
    expect(find.byKey(const Key('list_add_error')), findsNothing);
    await harness.dispose(tester);
  });

  testWidgets('composer fields and add button expose semantic labels', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    expect(find.bySemanticsLabel('Item name'), findsOneWidget);
    expect(find.bySemanticsLabel('Details (optional)'), findsOneWidget);
    final add = tester.getSemantics(find.bySemanticsLabel('Add item'));
    expect(add.flagsCollection.isButton, isTrue);
    expect(add.flagsCollection.isEnabled, Tristate.isFalse);

    await tester.enterText(find.byKey(const Key('list_add_title')), 'Milk');
    await tester.pump();
    final enabled = tester.getSemantics(find.bySemanticsLabel('Add item'));
    expect(enabled.flagsCollection.isEnabled, Tristate.isTrue);
    await harness.dispose(tester);
  });

  testWidgets('add button inserts one item with a null description', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.enterText(find.byKey(const Key('list_add_title')), 'Milk');
    await tester.pump();
    await tester.tap(find.byKey(const Key('list_add_button')));
    await pumpApp(tester, harness);

    final items = await tester.runAsync(
      () => (harness.db.select(
        harness.db.listItems,
      )..where((t) => t.listId.equals(list.id))).get(),
    );
    expect(items, hasLength(1));
    expect(items!.single.title, 'Milk');
    expect(items.single.description, isNull);
    await harness.dispose(tester);
  });

  testWidgets('adding with details does not leave details on the next item', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.enterText(find.byKey(const Key('list_add_title')), 'Milk');
    await tester.enterText(find.byKey(const Key('list_add_description')), '2L');
    await tester.tap(find.byKey(const Key('list_add_button')));
    await pumpApp(tester, harness);

    expect(
      tester
          .widget<TextField>(find.byKey(const Key('list_add_description')))
          .controller!
          .text,
      isEmpty,
    );
    expect(find.byKey(const Key('list_add_details_toggle')), findsNothing);

    await tester.enterText(find.byKey(const Key('list_add_title')), 'Bread');
    await tester.pump();
    await tester.tap(find.byKey(const Key('list_add_button')));
    await pumpApp(tester, harness);

    final items = await tester.runAsync(
      () =>
          (harness.db.select(harness.db.listItems)
                ..where((t) => t.listId.equals(list.id))
                ..orderBy([(t) => OrderingTerm.asc(t.position)]))
              .get(),
    );
    expect(items, hasLength(2));
    expect(items![0].description, '2L');
    expect(items[1].title, 'Bread');
    expect(items[1].description, isNull);
    await harness.dispose(tester);
  });

  testWidgets('successful add clears fields, focuses name, shows the item', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      for (var i = 1; i <= 20; i++) {
        await _insertItem(
          harness.db,
          id: 'item-$i',
          listId: list.id,
          title: 'Item $i',
          purchased: false,
          position: i,
        );
      }
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.enterText(find.byKey(const Key('list_add_title')), 'Newest');
    await tester.enterText(
      find.byKey(const Key('list_add_description')),
      'note',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('list_add_button')));
    await pumpApp(tester, harness);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(find.byKey(const Key('list_add_title')))
          .controller!
          .text,
      isEmpty,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('list_add_description')))
          .controller!
          .text,
      isEmpty,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('list_add_title')))
          .focusNode!
          .hasFocus,
      isTrue,
    );

    final itemRect = tester.getRect(find.text('Newest'));
    final composerRect = tester.getRect(
      find.byKey(const Key('list_add_composer')),
    );
    expect(itemRect.bottom, lessThanOrEqualTo(composerRect.top + 1));
    expect(itemRect.top, greaterThanOrEqualTo(0));
    await harness.dispose(tester);
  });

  testWidgets('name and details reject input past 50 and 70 characters', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.enterText(find.byKey(const Key('list_add_title')), 'a' * 51);
    await tester.enterText(
      find.byKey(const Key('list_add_description')),
      'b' * 71,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('list_add_title')))
          .controller!
          .text
          .length,
      50,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('list_add_description')))
          .controller!
          .text
          .length,
      70,
    );
    await harness.dispose(tester);
  });

  testWidgets('double tap on add creates exactly one item', (tester) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.enterText(find.byKey(const Key('list_add_title')), 'Milk');
    await tester.pump();
    await tester.tap(find.byKey(const Key('list_add_button')));
    await tester.tap(find.byKey(const Key('list_add_button')));
    await pumpApp(tester, harness);

    final items = await tester.runAsync(
      () => harness.db.select(harness.db.listItems).get(),
    );
    expect(items, hasLength(1));
    await harness.dispose(tester);
  });

  testWidgets('draft text survives ticking an item', (tester) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      await _insertItem(
        harness.db,
        id: 'milk',
        listId: list.id,
        title: 'Milk',
        purchased: false,
        position: 1,
      );
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    await tester.enterText(find.byKey(const Key('list_add_title')), 'Bread');
    await tester.enterText(
      find.byKey(const Key('list_add_description')),
      'loaf',
    );
    await tester.tap(find.byKey(const Key('item_checkbox_milk')));
    await pumpApp(tester, harness);

    expect(
      tester
          .widget<TextField>(find.byKey(const Key('list_add_title')))
          .controller!
          .text,
      'Bread',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('list_add_description')))
          .controller!
          .text,
      'loaf',
    );
    await harness.dispose(tester);
  });

  testWidgets('composer grows at text scale 2 and stays fully visible', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pump();

    expect(tester.takeException(), isNull);
    final composer = tester.getRect(find.byKey(const Key('list_add_composer')));
    final viewHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(composer.top, greaterThanOrEqualTo(0));
    expect(composer.bottom, lessThanOrEqualTo(viewHeight));
    expect(find.byKey(const Key('list_add_title')), findsOneWidget);
    expect(find.byKey(const Key('list_add_description')), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('scrolling a long list does not move the docked composer', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await tester.runAsync(() async {
      for (var i = 1; i <= 40; i++) {
        await _insertItem(
          harness.db,
          id: 'item-$i',
          listId: list.id,
          title: 'Item $i',
          purchased: false,
          position: i,
        );
      }
    });
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    final before = tester.getRect(find.byKey(const Key('list_add_composer')));
    await tester.drag(
      find.byKey(const Key('list_items_scroll')),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    final after = tester.getRect(find.byKey(const Key('list_add_composer')));
    expect(after, before);

    await tester.scrollUntilVisible(
      find.text('Item 40'),
      300,
      scrollable: find.descendant(
        of: find.byKey(const Key('list_items_scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    final last = tester.getRect(find.text('Item 40'));
    final dock = tester.getRect(find.byKey(const Key('list_add_dock')));
    expect(last.bottom, lessThanOrEqualTo(dock.top + 1));
    await harness.dispose(tester);
  });

  testWidgets('composer stays above a simulated keyboard', (tester) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();

    final composer = tester.getRect(find.byKey(const Key('list_add_composer')));
    final viewHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(composer.bottom, lessThanOrEqualTo(viewHeight - 300 + 0.5));
    expect(composer.top, greaterThanOrEqualTo(0));
    expect(composer.height, greaterThan(0));
    await harness.dispose(tester);
  });

  testWidgets('archived store list hides the composer', (tester) async {
    const listId = 'archived-store-list';
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(
        initialLocation: AppRoutes.listDetailsLocation(listId),
      ),
    );
    await tester.runAsync(() async {
      final store = await _stores(harness)
          .create(name: 'Lidl', colorKey: 'lime');
      await harness.db
          .into(harness.db.shoppingLists)
          .insert(
            ShoppingListsCompanion.insert(
              id: listId,
              storeId: store.id,
              name: 'Weekend',
              createdAt: DateTime.utc(2026, 1, 1, 13),
              updatedAt: DateTime.utc(2026, 1, 1, 13),
            ),
          );
      await _stores(harness).archive(store.id);
    });
    await pumpApp(tester, harness);

    expect(find.byType(ListScreen), findsOneWidget);
    expect(find.byKey(const Key('list_add_composer')), findsNothing);
    expect(find.byKey(const Key('list_add_title')), findsNothing);
    await harness.dispose(tester);
  });

  testWidgets('composer fields stay unfilled on the bluish control fill', (
    tester,
  ) async {
    final harness = await pumpTestApp(
      tester,
      router: AppRouter.create(initialLocation: AppRoutes.stores),
    );
    final (store, list) = await _seedList(tester, harness);
    await pumpApp(tester, harness);
    await _openList(tester, harness, store, list);

    final composer = find.byKey(const Key('list_add_composer'));
    final scheme = Theme.of(tester.element(composer)).colorScheme;
    final fill = tester.widget<DecoratedBox>(
      find.descendant(of: composer, matching: find.byType(DecoratedBox)).first,
    );
    expect((fill.decoration as BoxDecoration).color, scheme.surfaceContainer);

    for (final key in [
      const Key('list_add_title'),
      const Key('list_add_description'),
    ]) {
      final field = tester.widget<TextField>(find.byKey(key));
      expect(field.decoration?.filled, isFalse);
      expect(field.decoration?.focusedBorder, InputBorder.none);
      expect(field.decoration?.enabledBorder, InputBorder.none);
    }

    await tester.tap(find.byKey(const Key('list_add_title')));
    await tester.pump();
    final focusedFill = tester.widget<DecoratedBox>(
      find.descendant(of: composer, matching: find.byType(DecoratedBox)).first,
    );
    expect(
      (focusedFill.decoration as BoxDecoration).color,
      scheme.surfaceContainer,
    );
    expect(
      tester
          .widgetList<Material>(
            find.descendant(of: composer, matching: find.byType(Material)),
          )
          .where((material) => material.color == scheme.surfaceContainerHigh),
      isEmpty,
    );
    await harness.dispose(tester);
  });
}
