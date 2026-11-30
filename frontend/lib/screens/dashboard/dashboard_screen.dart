import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/responsive/breakpoints.dart';
import '../../core/utils/feriados.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/periodo.dart';
import '../../models/indicadores.dart';
import '../../services/operacao_api.dart';
import '../../widgets/common/aviso_feriado.dart';
import '../../widgets/common/erro_carregamento.dart';
import '../detalhes/detalhes_screen.dart';

// Cores de estado. Ficam aqui até existirem em AppColors.
const _kPositivo = Color(0xFF1E7B34);
const _kNegativo = Color(0xFFC62828);

class DashboardScreen extends StatefulWidget {
  final OperacaoApi api;
  final PeriodoConsulta periodo;
  final int versaoDados;
  final bool isRefreshing;
  final ValueChanged<InvestigationType> onOpenInvestigation;

  const DashboardScreen({
    super.key,
    required this.api,
    required this.periodo,
    required this.versaoDados,
    required this.isRefreshing,
    required this.onOpenInvestigation,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<Indicadores> _indicadores;

  /// Abaixo desta altura, dispositivos menores preferem rolar a comprimir o card.
  static const double _alturaMinimaCard = 170;
  static const double _proporcaoCard = 1.5;

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.periodo != widget.periodo ||
        oldWidget.versaoDados != widget.versaoDados) {
      _buscar();
    }
  }

  void _buscar() {
    _indicadores = widget.api.indicadores(
      dataInicio: widget.periodo.inicio,
      dataFim: widget.periodo.fim,
      comparacao: widget.periodo.comparacao,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Indicadores>(
      future: _indicadores,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErroCarregamento(
            mensagem: snapshot.error.toString(),
            onTentarNovamente: () => setState(_buscar),
          );
        }
        return _buildConteudo(snapshot.data!);
      },
    );
  }

  // ================================================================
  // CONTEÚDO
  // ================================================================

  Widget _buildConteudo(Indicadores dados) {
    final variacao =
        dados.comparacao?.variacaoPercentual ?? const <String, double?>{};

    final cards = <_DashboardKpi>[
      _DashboardKpi(
        title: 'Quilometragem',
        valor: Formatters.number(dados.quilometragem),
        unidade: 'km',
        detalhe: 'rodados no período',
        variacao: variacao['quilometragem'],
        semDados: dados.diasOperacao == 0,
        icon: Icons.route,
        type: InvestigationType.quilometragem,
      ),
      _DashboardKpi(
        title: 'Viagens',
        valor: Formatters.number(dados.viagens),
        detalhe:
            'de ${Formatters.number(dados.viagensProgramadas)} programadas',
        variacao: variacao['viagens'],
        semDados: dados.diasOperacao == 0,
        icon: Icons.directions_bus,
        type: InvestigationType.viagens,
      ),
      _DashboardKpi(
        title: 'Passageiros Pagantes',
        valor: Formatters.number(dados.passageirosPagantes),
        detalhe: 'passageiros',
        variacao: variacao['passageirosPagantes'],
        semDados: dados.diasPassageiros == 0,
        icon: Icons.people,
        type: InvestigationType.pagantes,
      ),
      _DashboardKpi(
        title: 'Gratuidades',
        valor: Formatters.number(dados.passageirosNaoPagantes),
        detalhe: 'passageiros não pagantes',
        variacao: variacao['passageirosNaoPagantes'],
        semDados: dados.diasPassageiros == 0,
        icon: Icons.card_membership,
        type: InvestigationType.gratuidades,
        // Em São Caetano do Sul os estudantes não pagam passagem: mais
        // gratuidades não é bom nem ruim, então a variação não leva cor.
        variacaoNeutra: true,
      ),
      _DashboardKpi(
        title: 'Financeiro',
        valor: Formatters.currency(dados.creditosVendidos),
        detalhe:
            'em créditos vendidos · ${Formatters.currency(dados.creditosUtilizados)} utilizados',
        variacao: variacao['creditosVendidos'],
        semDados: dados.diasFinanceiro == 0,
        icon: Icons.attach_money,
        type: InvestigationType.financeiro,
      ),
    ];

    final rotuloComparacao = _rotuloComparacao(dados.comparacao);

    // Aqui, fora dos cartões: a conta é a mesma para os cinco.
    final comparacao = dados.comparacao;
    final avisoPeriodo = _avisoFeriados(
      'O período',
      feriadosNoPeriodo(widget.periodo.inicio, widget.periodo.fim),
    );
    final avisoComparacao = comparacao == null
        ? null
        : _avisoFeriados(
            'A comparação',
            feriadosNoPeriodo(comparacao.dataInicio, comparacao.dataFim),
          );

    return LayoutBuilder(
      builder: (context, viewport) {
        final width = viewport.maxWidth;
        final horizontalPadding = width < 600
            ? 14.0
            : width < 1000
            ? 22.0
            : width < 1600
            ? 32.0
            : width < 2200
            ? 42.0
            : 56.0;
        final verticalPadding = width < 600 ? 12.0 : 16.0;

        // Cards ocupam toda a largura; a quantidade por linha acompanha a tela.
        final spacing = width < 600
            ? 12.0
            : width < 1200
            ? 16.0
            : 20.0;
        final columns = Breakpoints.getKpiColumnsForWidth(width);
        final alturaDisponivel = viewport.hasBoundedHeight
            ? viewport.maxHeight - verticalPadding * 2
            : double.infinity;

        int linhasPara(int quantidadeColunas) =>
            (cards.length / quantidadeColunas).ceil();
        final cardWidthNatural =
            (width - horizontalPadding * 2 - (columns - 1) * spacing) / columns;
        final rows = linhasPara(columns);
        final alturaCardNatural = cardWidthNatural / _proporcaoCard;
        final alturaCardMaxima =
            (alturaDisponivel - (rows - 1) * spacing) / rows;
        final alturaCard =
            width >= 768 &&
                viewport.hasBoundedHeight &&
                alturaCardNatural > alturaCardMaxima
            ? alturaCardMaxima.clamp(120.0, double.infinity).toDouble()
            : alturaCardNatural;
        final cardHeight = alturaCard;
        final cardWidth = cardHeight * _proporcaoCard;
        final alturaGrade = rows * cardHeight + (rows - 1) * spacing;

        final escalaDica = (width / 1440).clamp(0.9, 1.75).toDouble();
        final fonteDica = (18 * escalaDica).clamp(16.0, 32.0).toDouble();
        final iconeDica = (24 * escalaDica).clamp(22.0, 42.0).toDouble();
        final paddingVerticalDica = (10 * escalaDica)
            .clamp(10.0, 18.0)
            .toDouble();
        final alturaLinhaDica = fonteDica * 1.5 > iconeDica
            ? fonteDica * 1.5
            : iconeDica;
        final alturaDica = spacing + alturaLinhaDica + paddingVerticalDica * 2;

        // Sem título nem "Período" aqui: a data já aparece no selo
        // "Dados de referência" do topo, e o espaço vai todo para os cards.

        final dica = Padding(
          padding: EdgeInsets.only(top: spacing),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: 16 * escalaDica,
              vertical: paddingVerticalDica,
            ),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.12),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.touch_app_outlined,
                  color: AppColors.primary,
                  size: iconeDica,
                ),
                SizedBox(width: 10 * escalaDica),
                Expanded(
                  child: Text(
                    'Selecione um indicador para abrir a investigação detalhada.',
                    style: TextStyle(fontSize: fonteDica, height: 1.2),
                  ),
                ),
              ],
            ),
          ),
        );

        Widget grade(double cardWidth, double cardHeight) {
          final linhas = <Widget>[];
          for (var inicio = 0; inicio < cards.length; inicio += columns) {
            final fim = (inicio + columns).clamp(0, cards.length);
            final linha = cards.sublist(inicio, fim).map((card) {
              return SizedBox(
                width: cardWidth,
                height: cardHeight,
                child: _buildKpiCard(
                  card,
                  rotuloComparacao,
                  avisoPeriodo: avisoPeriodo,
                  avisoComparacao: avisoComparacao,
                  altura: cardHeight,
                  largura: cardWidth,
                ),
              );
            }).toList();

            linhas.add(
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < linha.length; i++) ...[
                    if (i > 0) SizedBox(width: spacing),
                    linha[i],
                  ],
                ],
              ),
            );
          }

          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < linhas.length; i++) ...[
                  if (i > 0) SizedBox(height: spacing),
                  linhas[i],
                ],
              ],
            ),
          );
        }

        // Desktop e TV mantêm toda a home visível; em telas menores a dica
        // desaparece primeiro para preservar espaço para os indicadores.
        final mostrarDica =
            !viewport.hasBoundedHeight ||
            alturaDisponivel - alturaGrade >= alturaDica;
        final cabeNaTela =
            viewport.hasBoundedHeight &&
            alturaGrade <= alturaDisponivel &&
            (width >= 768 || (columns > 1 && cardHeight >= _alturaMinimaCard));

        if (cabeNaTela) {
          return Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: grade(cardWidth, cardHeight)),
                if (mostrarDica) dica,
              ],
            ),
          );
        }

        // Fallback (celular / janela baixa): rolagem com altura fixa.
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [grade(cardWidth, cardHeight), dica],
          ),
        );
      },
    );
  }

  // ================================================================
  // CARD
  // ================================================================

  Widget _buildKpiCard(
    _DashboardKpi item,
    String rotuloComparacao, {
    required String? avisoPeriodo,
    required String? avisoComparacao,
    required double altura,
    required double largura,
  }) {
    final variacao = item.semDados ? null : item.variacao;

    // Em telas de TV, os cards crescem e a tipografia acompanha a distância
    // de visualização, sem deixar os conteúdos concentrados no canto.
    final tvScale = (altura / 250).clamp(0.72, 2.4);
    final compacto = altura < 150;
    final cardPadding = compacto ? 8.0 : (20.0 * tvScale).clamp(12.0, 36.0);
    final titleSize = compacto ? 11.0 : (18.0 * tvScale).clamp(13.0, 32.0);
    final valueSize = compacto ? 22.0 : (42.0 * tvScale).clamp(27.0, 100.0);
    final detailSize = compacto ? 9.0 : (16.0 * tvScale).clamp(11.0, 28.0);
    final variationSize = compacto ? 10.0 : (20.0 * tvScale).clamp(13.0, 54.0);
    final comparacaoSize = compacto
        ? 10.0
        : (variationSize * 0.55).clamp(13.0, 24.0);
    final avisoSize = (13.0 * tvScale).clamp(11.0, 25.0);

    // Sem variação não há comparação para explicar. O aviso do período continua:
    // ele fala do número do cartão, não da variação.
    final avisos = [?avisoPeriodo, if (variacao != null) ?avisoComparacao];

    // Variação: verde quando positiva, vermelha quando negativa. Num indicador
    // neutro (gratuidades), cinza nos dois sentidos: a seta já diz se subiu.
    final corVariacao = variacao == null || item.variacaoNeutra
        ? AppColors.textMuted
        : _corVariacao(variacao);
    final corDestaque = AppColors.primary;

    return Semantics(
      button: true,
      // O leitor de tela lê o mesmo que o cartão mostra. Sem isto, ele leria só
      // o título, e quem não enxerga a tela perderia o número.
      label: _textoLeitorDeTela(item, variacao, rotuloComparacao, avisos),
      // excludeSemantics: os Texts de dentro não são lidos de novo, um por um,
      // depois do label (o valor e a unidade saíam picados).
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.isRefreshing
              ? null
              : () => widget.onOpenInvestigation(item.type),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.primary, width: 1),
                ),
                child: Column(
                  children: [
                    Container(height: 6, color: corDestaque),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.all(cardPadding),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Cabeçalho: ícone e título.
                            Row(
                              children: [
                                Icon(
                                  item.icon,
                                  size: titleSize + 4,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    item.title,
                                    maxLines: 2,
                                    softWrap: true,
                                    style: TextStyle(
                                      fontSize: titleSize,
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: altura * 0.04),

                            // Valor principal + unidade. scaleDown evita cortar números longos.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    item.semDados ? '—' : item.valor,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: valueSize,
                                      fontWeight: FontWeight.w800,
                                      height: 1.1,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  if (item.unidade != null &&
                                      !item.semDados) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      item.unidade!,
                                      style: TextStyle(
                                        fontSize: valueSize * 0.4,
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),

                            // Contexto do indicador.
                            Text(
                              item.semDados
                                  ? 'Sem dados neste período'
                                  : item.detalhe,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: detailSize,
                                height: 1.25,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            // O aviso usa só o espaço que sobraria vazio: assim nunca empurra o
                            // resto do cartão para fora, em nenhuma largura.
                            if (avisos.isEmpty || compacto)
                              const Spacer()
                            else
                              Expanded(
                                child: _avisoDoCard(
                                  avisos.join('. '),
                                  avisoSize,
                                ),
                              ),

                            // Rodapé: variação em destaque vs. período de comparação.
                            if (variacao != null && !compacto)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Icon(
                                      variacao > 0
                                          ? Icons.trending_up
                                          : variacao < 0
                                          ? Icons.trending_down
                                          : Icons.trending_flat,
                                      size: variationSize * 1.1,
                                      color: corVariacao,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      Formatters.percentage(variacao),
                                      style: TextStyle(
                                        color: corVariacao,
                                        fontSize: variationSize,
                                        fontWeight: FontWeight.w800,
                                        height: 1,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      rotuloComparacao,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: comparacaoSize,
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Mostra as linhas que couberem na altura que sobrou; o resto vira reticências,
  /// e o Tooltip do aviso tem o texto inteiro.
  Widget _avisoDoCard(String texto, double tamanho) {
    const respiro = 4.0;

    return LayoutBuilder(
      builder: (context, area) {
        final linha = tamanho * AvisoFeriado.alturaDaLinha;
        final linhas = ((area.maxHeight - respiro) / linha).floor();
        if (linhas < 1) return const SizedBox.shrink();

        return Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: const EdgeInsets.only(bottom: respiro),
            child: AvisoFeriado(
              texto: texto,
              tamanho: tamanho,
              maxLinhas: linhas.clamp(1, 3),
            ),
          ),
        );
      },
    );
  }

  /// "Quilometragem, 70.241 km, queda de 4,0% em relação a 01/09 – 07/09".
  /// Mesmos números e mesma formatação do cartão, em frase.
  String _textoLeitorDeTela(
    _DashboardKpi item,
    double? variacao,
    String rotuloComparacao,
    List<String> avisos,
  ) {
    if (item.semDados) return '${item.title}, sem dados neste período';

    final valor = item.unidade == null
        ? item.valor
        : '${item.valor} ${item.unidade}';
    final partes = [item.title, valor];

    if (variacao != null) {
      // "vs. 01/09 – 07/09" no cartão vira "em relação a 01/09 – 07/09".
      final periodo = rotuloComparacao.replaceFirst('vs. ', 'em relação a ');
      final pct = Formatters.percentage(variacao.abs(), showSign: false);
      partes.add(
        variacao == 0
            ? 'sem variação $periodo'
            : '${variacao > 0 ? 'alta' : 'queda'} de $pct $periodo',
      );
    }

    // O aviso de feriado também aparece no cartão; como o excludeSemantics
    // esconde os textos de dentro, ele precisa estar aqui para ser lido.
    return [partes.join(', '), ...avisos].join('. ');
  }

  /// Verde quando a variação é positiva, vermelho quando é negativa.
  Color _corVariacao(double v) {
    if (v == 0) return AppColors.textMuted;
    return v > 0 ? _kPositivo : _kNegativo;
  }

  // ================================================================
  // RÓTULOS
  // ================================================================

  String _diaMes(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  /// null quando não há feriado, para o cartão não reservar espaço à toa.
  String? _avisoFeriados(String sujeito, List<Feriado> feriados) =>
      feriados.isEmpty ? null : '$sujeito ${incluiFeriados(feriados)}';

  String _rotuloComparacao(ComparacaoIndicadores? c) {
    if (c == null) return '';
    return c.dataInicio == c.dataFim
        ? 'vs. ${_diaMes(c.dataInicio)}'
        : 'vs. ${_diaMes(c.dataInicio)} – ${_diaMes(c.dataFim)}';
  }
}

// ==================================================================
// MODELO INTERNO DO CARD
// ==================================================================

class _DashboardKpi {
  final String title;
  final String valor;
  final String detalhe;
  final String? unidade;
  final double? variacao;
  final bool semDados;
  final IconData icon;
  final InvestigationType type;

  /// true: a variação aparece em cor neutra, sem verde nem vermelho, porque
  /// subir ou descer não é bom nem ruim para este indicador.
  final bool variacaoNeutra;

  const _DashboardKpi({
    required this.title,
    required this.valor,
    required this.detalhe,
    this.unidade,
    required this.variacao,
    required this.semDados,
    required this.icon,
    required this.type,
    this.variacaoNeutra = false,
  });
}
