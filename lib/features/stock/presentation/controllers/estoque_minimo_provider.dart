import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../batches/presentation/controllers/batches_provider.dart';
import '../../../products/domain/entities/product.dart';
import '../../../products/presentation/controllers/products_provider.dart';

/// Saldo de um produto comparado com o estoque mínimo configurado no cadastro.
class SaldoProduto {
  final String produtoId;
  final String nome;
  final String unidade;
  final int saldo;
  final int minimo;

  const SaldoProduto({
    required this.produtoId,
    required this.nome,
    required this.unidade,
    required this.saldo,
    required this.minimo,
  });

  /// Chegou ao mínimo (10 de 10 já avisa) ou passou dele. Mínimo 0 = sem aviso.
  bool get noMinimo => atingiuEstoqueMinimo(saldo: saldo, minimo: minimo);

  String get resumo => 'Saldo: $saldo $unidade · mínimo: $minimo $unidade';
}

bool atingiuEstoqueMinimo({required int saldo, required int minimo}) =>
    minimo > 0 && saldo <= minimo;

/// Junta os produtos com a quantidade disponível. Produto sem lote tem saldo 0.
List<SaldoProduto> calcularSaldos(
  List<Product> produtos,
  Map<String, int> quantidades,
) =>
    [
      for (final p in produtos)
        SaldoProduto(
          produtoId: p.id,
          nome: p.name,
          unidade: p.unit.isEmpty ? 'un' : p.unit,
          saldo: quantidades[p.id] ?? 0,
          minimo: p.minimumStock,
        ),
    ];

/// Produtos que ACABARAM de chegar ao mínimo: já eram conhecidos e estavam fora do aviso.
/// Na primeira carga, e para produtos que ainda não tinham aparecido, não avisa nada.
List<SaldoProduto> novosNoMinimo(
  List<SaldoProduto>? antes,
  List<SaldoProduto>? agora,
) {
  if (antes == null || agora == null) return const [];
  final anteriores = {for (final s in antes) s.produtoId: s};
  return [
    for (final s in agora)
      if (s.noMinimo && anteriores[s.produtoId]?.noMinimo == false) s,
  ];
}

/// Texto do aviso (vários de uma vez viram uma mensagem só).
String textoAvisoMinimo(List<SaldoProduto> itens) {
  if (itens.length == 1) {
    final s = itens.first;
    return 'Estoque mínimo: ${s.nome}. ${s.resumo}';
  }
  return 'Estoque mínimo: ${itens.length} produtos precisam de reposição';
}

/// Saldo de todos os produtos ativos, calculado em memória com os dados em tempo real que
/// o app já lê (não grava nada). Nulo enquanto carrega ou se uma leitura falhar: sem os
/// dois lados não dá para afirmar que falta estoque.
final saldosProvider = Provider<List<SaldoProduto>?>((ref) {
  final produtos = ref.watch(productsProvider);
  final quantidades = ref.watch(productAvailableQtyAsyncProvider);
  if (produtos.isLoading ||
      quantidades.isLoading ||
      produtos.hasError ||
      quantidades.hasError) {
    return null;
  }
  final listaProdutos = produtos.valueOrNull;
  final mapa = quantidades.valueOrNull;
  if (listaProdutos == null || mapa == null) return null;
  return calcularSaldos(listaProdutos, mapa);
});

/// Produtos no mínimo ou abaixo dele, dos que mais precisam (menor saldo em relação ao
/// mínimo) para os que menos precisam. Vazio enquanto carrega.
final produtosNoMinimoProvider = Provider<List<SaldoProduto>>((ref) {
  final lista = [
    for (final s in ref.watch(saldosProvider) ?? const <SaldoProduto>[])
      if (s.noMinimo) s,
  ];
  lista.sort((a, b) {
    final c = (a.saldo / a.minimo).compareTo(b.saldo / b.minimo);
    return c != 0 ? c : a.nome.compareTo(b.nome);
  });
  return lista;
});
