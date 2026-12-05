import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nes300/main.dart';
import 'package:nes300/screens/page_screen.dart';

void main() {
  testWidgets('library page renders', (tester) async {
    await tester.pumpWidget(const Nes300App());

    expect(find.text('NES300'), findsOneWidget);
    expect(find.text('Page 01'), findsOneWidget);
  });

  testWidgets('page screen shows numbered game buttons', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PageScreen(page: 1)));
    await tester.pump();

    expect(find.text('Previous'), findsOneWidget);
    expect(find.text('1942'), findsOneWidget);
    expect(find.text('Contra'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
  });
}
