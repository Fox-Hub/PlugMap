import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plug_map/data/inventory_store.dart';
import 'package:plug_map/home/home_screen.dart';
import 'package:plug_map/layout/breakpoints.dart';
import 'package:plug_map/models/inventory.dart';
import 'package:plug_map/theme/app_theme.dart';

InventorySnapshot _sampleSnapshot() {
  return const InventorySnapshot(
    devices: [
      DeviceItem(
        id: 'd1',
        name: 'MacBook Pro',
        kind: 'PC',
        ioRole: DeviceIoRole.output,
      ),
      DeviceItem(
        id: 'd2',
        name: 'Studio Display',
        kind: 'モニター',
        ioRole: DeviceIoRole.input,
      ),
    ],
    cables: [
      CableItem(
        id: 'c1',
        name: 'Thunderbolt',
        spec: 'USB-C ↔ USB-C',
        lengthCm: 100,
        category: CableCategory.usb,
      ),
      CableItem(
        id: 'c2',
        name: '予備 USB-C',
        spec: 'USB-C ↔ USB-C',
        lengthCm: 200,
        category: CableCategory.usb,
      ),
    ],
    connections: [
      ConnectionLink(
        id: 'l1',
        leftDeviceId: 'd1',
        cableId: 'c1',
        rightDeviceId: 'd2',
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Home shows map columns', (tester) async {
    final snapshot = _sampleSnapshot();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPlugMapTheme(),
        home: HomeScreen(initialSnapshot: snapshot),
      ),
    );
    await tester.pump();

    expect(find.text('PlugMap'), findsOneWidget);
    expect(find.text('出力'), findsWidgets);
    expect(find.text('ケーブル'), findsWidgets);
    expect(find.text('入力 / I/O'), findsOneWidget);
    expect(find.text('MacBook Pro'), findsOneWidget);
    expect(find.byTooltip('アカウント'), findsOneWidget);
    expect(find.byTooltip('追加'), findsOneWidget);
    expect(find.byTooltip('ケーブルを検索'), findsOneWidget);
    expect(find.text('その他'), findsOneWidget);

    await tester.tap(find.byTooltip('アカウント'));
    await tester.pumpAndSettle();
    expect(find.text('アカウント'), findsWidgets);
    expect(
      find.textContaining('クラウド同期は未設定').evaluate().isNotEmpty ||
          find.textContaining('ログイン').evaluate().isNotEmpty,
      isTrue,
    );
    Navigator.of(tester.element(find.text('アカウント').last)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('ケーブルを検索'));
    await tester.pumpAndSettle();
    expect(find.text('ケーブルを検索'), findsWidgets);
    expect(find.text('使用中'), findsWidgets);
    expect(find.text('Thunderbolt'), findsWidgets);
    Navigator.of(tester.element(find.text('使用中').first)).pop();
    await tester.pumpAndSettle();

    expect(
      find.text('余り').evaluate().isNotEmpty ||
          find.text('余りケーブル').evaluate().isNotEmpty,
      isTrue,
    );

    await tester.longPress(find.text('MacBook Pro'));
    await tester.pumpAndSettle();
    expect(find.text('編集'), findsOneWidget);
  });

  testWidgets('Wide layout keeps spare pane and opens side panel', (
    tester,
  ) async {
    final view = tester.view;
    view.physicalSize = const Size(1280, 800);
    view.devicePixelRatio = 1;
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildPlugMapTheme(),
        home: HomeScreen(initialSnapshot: _sampleSnapshot()),
      ),
    );
    await tester.pump();

    final context = tester.element(find.byType(HomeScreen));
    expect(isPlugMapWide(context), isTrue);
    expect(find.text('出力'), findsWidgets);
    expect(find.text('余り'), findsOneWidget);
    expect(find.text('予備 USB-C'), findsOneWidget);
    expect(find.text('未接続のケーブル'), findsOneWidget);

    await tester.tap(find.byTooltip('アカウント'));
    await tester.pumpAndSettle();
    expect(find.text('アカウント'), findsWidgets);
    expect(
      find.textContaining('クラウド同期は未設定').evaluate().isNotEmpty ||
          find.textContaining('ログイン').evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('Phone landscape stays single-pane even when width is wide', (
    tester,
  ) async {
    final view = tester.view;
    // iPhone 横画面相当: 幅は 840 超でも短辺はスマホ
    view.physicalSize = const Size(844, 390);
    view.devicePixelRatio = 1;
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildPlugMapTheme(),
        home: HomeScreen(initialSnapshot: _sampleSnapshot()),
      ),
    );
    await tester.pump();

    final context = tester.element(find.byType(HomeScreen));
    expect(isPlugMapWide(context), isFalse);
    expect(tester.takeException(), isNull);
    expect(find.text('出力'), findsWidgets);
    expect(find.text('余り'), findsOneWidget);
  });

  test('Inventory persists across store instances', () async {
    final tempDir = await Directory.systemTemp.createTemp('plugmap_test_');
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final store = InventoryStore(documentsDirectory: tempDir);
    final first = await store.loadOrSeed();
    expect(first.snapshot.devices, isEmpty);

    final updated = InventorySnapshot(
      devices: const [
        DeviceItem(
          id: 'd1',
          name: 'Saved Device',
          kind: 'PC',
          ioRole: DeviceIoRole.output,
        ),
      ],
      cables: first.snapshot.cables,
      connections: first.snapshot.connections,
    );
    await store.save(updated);

    final reloaded =
        await InventoryStore(documentsDirectory: tempDir).loadOrSeed();
    expect(reloaded.snapshot.devices.first.name, 'Saved Device');
  });
}
