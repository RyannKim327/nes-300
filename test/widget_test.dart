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

  testWidgets('page screen shows game selection and controls', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PageScreen(page: 1)));
    await tester.pump();

    expect(find.text('GAME MENU'), findsOneWidget);
    expect(find.text('PAGE 1'), findsOneWidget);
    expect(find.textContaining('1. 1942'), findsOneWidget);
    expect(find.textContaining('10. Contra'), findsOneWidget);
    expect(find.text('> '), findsOneWidget);
    expect(find.text('SELECT'), findsOneWidget);
    expect(find.text('START'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
  });
}
