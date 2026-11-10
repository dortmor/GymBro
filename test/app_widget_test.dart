import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/main.dart';

void main() {
  testWidgets('Carga y navega por GymBroApp sin lanzar excepciones de aserción', (WidgetTester tester) async {
    await tester.pumpWidget(const GymBroApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Tap en pestaña Ejercicios
    final ejerciciosTab = find.text('Ejercicios');
    if (ejerciciosTab.evaluate().isNotEmpty) {
      await tester.tap(ejerciciosTab);
      await tester.pump(const Duration(milliseconds: 300));
    }

    // Tap en pestaña Historial
    final historialTab = find.text('Historial');
    if (historialTab.evaluate().isNotEmpty) {
      await tester.tap(historialTab);
      await tester.pump(const Duration(milliseconds: 300));
    }

    // Tap en pestaña Perfil
    final perfilTab = find.text('Perfil');
    if (perfilTab.evaluate().isNotEmpty) {
      await tester.tap(perfilTab);
      await tester.pump(const Duration(milliseconds: 300));
    }
  });
}
