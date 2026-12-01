// Editar um produto não pode perder nenhum dado. Salvar substitui o cadastro inteiro e a
// edição abre só com o id: antes, mudar o estoque mínimo apagava o código de barras.
import 'package:educastock/core/firebase/firebase_providers.dart';
import 'package:educastock/features/auth/presentation/controllers/auth_provider.dart';
import 'package:educastock/features/products/presentation/pages/product_form_page.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_data.dart';

void main() {
  Future<void> quadros(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  // (caso, unidade gravada, unidade mostrada, tamanho mostrado)
  for (final (caso, unidade, mostrada, tamanho) in [
    ('unidade simples', 'un', 'un', ''),
    ('por quilo', 'kg', 'kg', ''),
    ('por grama', 'g', 'g', ''),
    ('por litro', 'L', 'L', ''),
    ('por mL', 'mL', 'mL', ''),
    ('com tamanho em mL', '500mL', 'mL', '500'),
    ('com tamanho em kg', '5kg', 'kg', '5'),
    ('com tamanho em g', '500g', 'g', '500'),
    ('com tamanho em L', '1L', 'L', '1'),
  ]) {
    testWidgets('mudar só o estoque mínimo preserva todo o cadastro ($caso)',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(800, 2600);
      addTearDown(tester.view.reset);

      final db = FakeFirebaseFirestore();
      final original = <String, dynamic>{
        'name': 'Arroz tipo 1',
        'brand': 'Camil',
        'category': 'alimento',
        'unit': unidade,
        'barcode': '7896006716112',
        'imageUrl': null,
        'description': 'Pacote fechado',
        'isPerishable': true,
        'minimumStock': 10,
        'createdAt': DateTime(2025, 2, 1).toIso8601String(),
        'createdBy': 'uid-original',
        'isActive': true,
      };
      await db.collection('products').doc('p1').set(original);

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('inicio'))),
          GoRoute(
              path: '/editar',
              builder: (_, __) => const ProductFormPage(productId: 'p1')),
        ],
      );
      addTearDown(router.dispose);
      final container = ProviderContainer(overrides: [
        firestoreProvider.overrideWithValue(db),
        authStateProvider.overrideWith((ref) => Stream.value(kAdminUser)),
      ]);
      container.listen(currentUserProvider, (_, __) {});
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ));
      await quadros(tester);
      router.push('/editar');
      await quadros(tester);
      expect(find.text('Arroz tipo 1'), findsWidgets);

      // Mostra a unidade certa ("kg" aparecia como "k" + "g").
      expect(find.text(mostrada), findsWidgets);
      for (final errado in ['k', 'm', '500m']) {
        expect(find.text(errado), findsNothing);
      }
      if (tamanho.isNotEmpty) expect(find.text(tamanho), findsOneWidget);

      final mais = find.byIcon(Icons.add_rounded);
      final linha = find.ancestor(
          of: find.text('Estoque Mínimo'), matching: find.byType(Row));
      await tester.tap(find.descendant(of: linha.first, matching: mais).first);
      await tester.pump();
      await tester.tap(find.text('Salvar Alterações'));
      await quadros(tester);

      final depois = (await db.collection('products').doc('p1').get()).data()!;
      expect(depois, {...original, 'minimumStock': 11});
      expect(find.text('inicio'), findsOneWidget); // salvou e voltou
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 12));
      container.dispose();
    });
  }
}
