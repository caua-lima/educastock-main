// Estoque mínimo por produto: regra (chegou ao mínimo), transição (só avisa quando
// acaba de chegar), leitura em tempo real e o aviso na tela.
import 'package:educastock/core/firebase/firebase_providers.dart';
import 'package:educastock/core/router/app_navigation_shell.dart';
import 'package:educastock/features/auth/domain/entities/app_user.dart';
import 'package:educastock/features/auth/presentation/controllers/auth_provider.dart';
import 'package:educastock/features/products/domain/entities/product.dart';
import 'package:educastock/features/stock/presentation/controllers/estoque_minimo_provider.dart';
import 'package:educastock/features/stock/presentation/widgets/estoque_minimo_aviso.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_data.dart';

SaldoProduto _saldo(String id, int saldo, int minimo) => SaldoProduto(
    produtoId: id, nome: id, unidade: 'kg', saldo: saldo, minimo: minimo);

Future<void> _produto(FakeFirebaseFirestore db, String id, int minimo) =>
    db.collection('products').doc(id).set(Product(
          id: id,
          name: id,
          category: ProductCategory.alimento,
          unit: 'kg',
          isPerishable: true,
          minimumStock: minimo,
          createdAt: DateTime(2026),
          createdBy: 'u',
        ).toMap());

Future<void> _lote(FakeFirebaseFirestore db, String id, String produto, int qtd) =>
    db.collection('batches').doc(id).set({
      'productId': produto,
      'productName': produto,
      'quantity': qtd,
      'initialQuantity': 50,
      'expiryDate': null,
      'noExpiry': true,
      'entryDate': DateTime(2026).toIso8601String(),
      'origin': 'doacao',
      'status': 'disponivel',
      'createdBy': 'u',
      'createdAt': DateTime(2026).toIso8601String(),
    });

void main() {
  group('regra', () {
    test('avisa exatamente no mínimo e abaixo dele, nunca acima', () {
      expect(atingiuEstoqueMinimo(saldo: 11, minimo: 10), isFalse);
      expect(atingiuEstoqueMinimo(saldo: 10, minimo: 10), isTrue);
      expect(atingiuEstoqueMinimo(saldo: 0, minimo: 10), isTrue);
    });

    test('mínimo 0 = sem aviso, mesmo com o estoque zerado', () {
      expect(atingiuEstoqueMinimo(saldo: 0, minimo: 0), isFalse);
    });
  });

  group('quando avisar', () {
    test('na primeira carga e ao recarregar, não avisa nada', () {
      expect(novosNoMinimo(null, [_saldo('Arroz', 1, 10)]), isEmpty);
      expect(novosNoMinimo([_saldo('Arroz', 20, 10)], null), isEmpty);
    });

    test('produto que ainda não tinha aparecido não gera aviso', () {
      expect(novosNoMinimo(const [], [_saldo('Arroz', 1, 10)]), isEmpty);
    });

    test('avisa uma vez ao chegar; não repete; avisa de novo depois de repor', () {
      final acima = [_saldo('Arroz', 12, 10)];
      final no = [_saldo('Arroz', 10, 10)];
      final abaixo = [_saldo('Arroz', 8, 10)];
      expect(novosNoMinimo(acima, no).single.nome, 'Arroz');
      expect(novosNoMinimo(no, abaixo), isEmpty);
      expect(novosNoMinimo(abaixo, acima), isEmpty);
      expect(novosNoMinimo(acima, abaixo), hasLength(1));
    });

    test('vários de uma vez viram uma mensagem só', () {
      expect(textoAvisoMinimo([_saldo('Arroz', 10, 10)]),
          'Estoque mínimo: Arroz. Saldo: 10 kg · mínimo: 10 kg');
      expect(textoAvisoMinimo([_saldo('a', 0, 1), _saldo('b', 0, 1)]),
          contains('2 produtos'));
    });
  });

  test('soma os lotes, inclui produto sem lote e ordena pelo mais urgente', () async {
    final db = FakeFirebaseFirestore();
    await _produto(db, 'Arroz', 10);
    await _produto(db, 'Feijao', 5);
    await _produto(db, 'Sal', 0);
    await _produto(db, 'Leite', 10);
    await _lote(db, 'l1', 'Arroz', 6);
    await _lote(db, 'l2', 'Arroz', 4);
    await _lote(db, 'l3', 'Leite', 11);
    final c = ProviderContainer(
        overrides: [firestoreProvider.overrideWithValue(db)]);
    addTearDown(c.dispose);
    c.listen(produtosNoMinimoProvider, (_, __) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect([for (final s in c.read(produtosNoMinimoProvider)) '${s.nome} ${s.saldo}'],
        ['Feijao 0', 'Arroz 10']);
  });

  Widget app(FakeFirebaseFirestore db, AppUser usuario) => ProviderScope(
        overrides: [
          firestoreProvider.overrideWithValue(db),
          authStateProvider.overrideWith((ref) => Stream.value(usuario)),
        ],
        child: const MaterialApp(
          home: AppNavigationShell(
            location: '/dashboard',
            child: SingleChildScrollView(child: EstoqueMinimoCard()),
          ),
        ),
      );

  Future<void> quadros(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('arroz chega a 10 kg: avisa na tela, mostra no painel e some ao repor',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final db = FakeFirebaseFirestore();
    await _produto(db, 'Arroz', 10);
    await _lote(db, 'l1', 'Arroz', 12);

    await tester.pumpWidget(app(db, kAdminUser));
    await quadros(tester);
    expect(find.textContaining('Estoque mínimo:'), findsNothing);
    expect(find.text('1 produto no estoque mínimo'), findsNothing);

    await db.collection('batches').doc('l1').update({'quantity': 10});
    await quadros(tester);
    expect(find.text('Estoque mínimo: Arroz. Saldo: 10 kg · mínimo: 10 kg'),
        findsOneWidget);
    expect(find.text('1 produto no estoque mínimo'), findsOneWidget);

    // A lista abre com o saldo e o mínimo.
    await tester.tap(find.text('1 produto no estoque mínimo'));
    await quadros(tester);
    expect(find.text('Saldo: 10 kg · mínimo: 10 kg'), findsOneWidget);
    Navigator.of(tester.element(find.byType(ListTile))).pop();
    await quadros(tester);

    // O aviso some sozinho; repor tira o produto do painel.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.textContaining('Estoque mínimo: Arroz'), findsNothing);
    await db.collection('batches').doc('l1').update({'quantity': 30});
    await quadros(tester);
    expect(find.text('1 produto no estoque mínimo'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('abrir o app com produtos já no mínimo mostra o cartão, sem aviso',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final db = FakeFirebaseFirestore();
    await _produto(db, 'Arroz', 10);
    await _lote(db, 'l1', 'Arroz', 3);
    await tester.pumpWidget(app(db, kAdminUser));
    await quadros(tester);
    expect(find.text('1 produto no estoque mínimo'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
