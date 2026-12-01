import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/design_system/design_system.dart';
import '../controllers/estoque_minimo_provider.dart';

/// Aviso do painel: quantos produtos chegaram ao estoque mínimo. Toque para ver a lista.
/// Não ocupa espaço quando não há nenhum (ou enquanto carrega).
class EstoqueMinimoCard extends ConsumerWidget {
  const EstoqueMinimoCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itens = ref.watch(produtosNoMinimoProvider);
    if (itens.isEmpty) return const SizedBox.shrink();
    final n = itens.length;
    final nomes = itens.take(3).map((s) => s.nome).join(', ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 0),
      child: EstoqueMinimoFaixa(
        titulo: n == 1
            ? '1 produto no estoque mínimo'
            : '$n produtos no estoque mínimo',
        texto: n > 3 ? '$nomes e mais ${n - 3}' : nomes,
        onTap: () => _abrirLista(context, itens),
      ),
    );
  }

  void _abrirLista(BuildContext context, List<SaldoProduto> itens) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true, // acima da barra de abas
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.7),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: itens.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
                  child: Text('Estoque mínimo',
                      style: AppTypography.headingSmall.copyWith(
                          color: Theme.of(sheet).colorScheme.onSurface)),
                );
              }
              final s = itens[i - 1];
              return ListTile(
                leading: Icon(
                  s.saldo == 0
                      ? Icons.remove_shopping_cart_rounded
                      : Icons.inventory_2_rounded,
                  color:
                      s.saldo == 0 ? AppColors.danger600 : AppColors.warning600,
                ),
                title: Text(s.nome),
                subtitle: Text(s.resumo),
                onTap: () {
                  Navigator.of(sheet).pop();
                  if (context.mounted) context.push('/products/${s.produtoId}');
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Faixa de aviso usada no painel e na tela do produto.
class EstoqueMinimoFaixa extends StatelessWidget {
  final String titulo;
  final String texto;
  final VoidCallback? onTap;

  const EstoqueMinimoFaixa({
    super.key,
    required this.titulo,
    required this.texto,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final borda = BorderRadius.circular(AppRadius.card);
    return Material(
      color: AppColors.warning600.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: borda,
        side: BorderSide(color: AppColors.warning600.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        borderRadius: borda,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              const Icon(Icons.production_quantity_limits_rounded,
                  color: AppColors.warning600),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo,
                        style: AppTypography.labelLarge
                            .copyWith(color: cs.onSurface)),
                    Text(
                      texto,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall
                          .copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
