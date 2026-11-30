// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:semob_scs/app/app.dart';
import 'package:semob_scs/core/constants/app_colors.dart';
import 'package:semob_scs/core/responsive/breakpoints.dart';
import 'package:semob_scs/core/utils/periodo.dart';
import 'package:semob_scs/models/indicadores.dart';
import 'package:semob_scs/screens/dashboard/dashboard_screen.dart';
import 'package:semob_scs/services/operacao_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // O app lê a sessão salva ao abrir. Nos testes não existe o armazenamento
  // do aparelho: começa vazio, ou seja, sem ninguém logado (abre no login).
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('SemobApp smoke test on default viewport', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SemobApp());
    expect(find.byType(SemobApp), findsOneWidget);
  });

  testWidgets('SemobApp renders cleanly on Desktop resolution (1440x900)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const SemobApp());
    await tester.pumpAndSettle();

    expect(find.byType(SemobApp), findsOneWidget);
  });

  testWidgets('SemobApp renders cleanly on Tablet resolution (820x1180)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(820, 1180);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const SemobApp());
    await tester.pumpAndSettle();

    expect(find.byType(SemobApp), findsOneWidget);
  });

  testWidgets('SemobApp renders cleanly on Mobile resolution (390x844)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const SemobApp());
    await tester.pumpAndSettle();

    expect(find.byType(SemobApp), findsOneWidget);
  });

  test('AppColors institutional palette conforms to specifications', () {
    expect(AppColors.primary, const Color(0xFF3D5D9A));
    expect(AppColors.textPrimary, const Color(0xFF183B70));
    expect(AppColors.background, const Color(0xFFF5F7FA));
    expect(AppColors.card, const Color(0xFFE2E8F0));
    expect(AppColors.textSecondary, const Color(0xFF1F2937));
    expect(AppColors.textMuted, const Color(0xFF334155));
  });

  test('KPI grid uses readable column counts at target widths', () {
    expect(Breakpoints.getKpiColumnsForWidth(320), 1);
    expect(Breakpoints.getKpiColumnsForWidth(430), 1);
    expect(Breakpoints.getKpiColumnsForWidth(767), 2);
    expect(Breakpoints.getKpiColumnsForWidth(768), 3);
    expect(Breakpoints.getKpiColumnsForWidth(1024), 3);
    expect(Breakpoints.getKpiColumnsForWidth(1366), 3);
    expect(Breakpoints.getKpiColumnsForWidth(1440), 3);
    expect(Breakpoints.getKpiColumnsForWidth(1600), 3);
    expect(Breakpoints.getKpiColumnsForWidth(1920), 3);
    expect(Breakpoints.getKpiColumnsForWidth(2560), 3);
  });

  testWidgets('large-screen text is scaled up for distant viewing', (
    WidgetTester tester,
  ) async {
    Widget preview() => MaterialApp(
      home: Builder(
        builder: (context) => Breakpoints.withLargeScreenTextScale(
          context,
          const Scaffold(
            body: Center(
              child: Text('Texto legível', style: TextStyle(fontSize: 20)),
            ),
          ),
        ),
      ),
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());
    await tester.pumpWidget(preview());
    await tester.pumpAndSettle();
    final mobileHeight = tester.getSize(find.text('Texto legível')).height;

    tester.view.physicalSize = const Size(2560, 1440);
    await tester.pumpWidget(preview());
    await tester.pumpAndSettle();
    final tvHeight = tester.getSize(find.text('Texto legível')).height;
    expect(tvHeight, greaterThan(mobileHeight * 1.7));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dashboard cards span wide screens and stack on mobile', (
    WidgetTester tester,
  ) async {
    final titles = [
      'Quilometragem',
      'Viagens',
      'Passageiros Pagantes',
      'Gratuidades',
      'Financeiro',
    ];

    tester.view.physicalSize = const Size(1792, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());

    Widget dashboard() => MaterialApp(
      home: DashboardScreen(
        api: _FakeOperacaoApi(),
        periodo: PeriodoConsulta(
          inicio: DateTime(2026, 9, 14),
          fim: DateTime(2026, 9, 14),
          comparacao: 'anterior',
        ),
        versaoDados: 0,
        isRefreshing: false,
        onOpenInvestigation: (_) {},
      ),
    );

    void expectCardShapeAndBlueStyle() {
      for (final title in titles) {
        final card = find
            .ancestor(
              of: find.text(title),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is SizedBox &&
                    widget.width != null &&
                    widget.height != null,
              ),
            )
            .first;
        final size = tester.getSize(card);
        expect(size.width / size.height, closeTo(1.5, 0.02), reason: title);

        final border = find.descendant(
          of: card,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).border != null,
          ),
        );
        final decoration =
            tester.widget<Container>(border).decoration! as BoxDecoration;
        expect(decoration.border!.top.color, AppColors.primary, reason: title);
      }
    }

    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();

    expectCardShapeAndBlueStyle();
    final desktopTops = [
      for (final title in titles) tester.getTopLeft(find.text(title)).dy,
    ];
    expect(
      desktopTops.take(3).every((top) => (top - desktopTops.first).abs() < 1),
      isTrue,
    );
    expect((desktopTops[4] - desktopTops[3]).abs() < 1, isTrue);
    expect(desktopTops[3], greaterThan(desktopTops[0]));
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(768, 350);
    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsNothing);
    expectCardShapeAndBlueStyle();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(900, 450);
    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsNothing);
    for (final title in titles) {
      expect(tester.getBottomLeft(find.text(title)).dy, lessThan(450));
    }
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1024, 500);
    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(2560, 900);
    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsNothing);
    final tvTops = [
      for (final title in titles) tester.getTopLeft(find.text(title)).dy,
    ];
    expect(
      tvTops.take(3).every((top) => (top - tvTops.first).abs() < 1),
      isTrue,
    );
    expect(tvTops[3], greaterThan(tvTops[0]));

    tester.view.physicalSize = const Size(2560, 1440);
    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsNothing);
    final dica = tester.widget<Text>(
      find.text('Selecione um indicador para abrir a investigação detalhada.'),
    );
    expect(dica.style!.fontSize, greaterThan(30));
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();

    final mobileTops = [
      for (final title in titles) tester.getTopLeft(find.text(title)).dy,
    ];
    expectCardShapeAndBlueStyle();
    expect(mobileTops, orderedEquals(mobileTops.toList()..sort()));
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FakeOperacaoApi extends OperacaoApi {
  @override
  Future<Indicadores> indicadores({
    required DateTime dataInicio,
    required DateTime dataFim,
    String comparacao = 'anterior',
    String? dias,
  }) async => const Indicadores(
    quilometragem: 10058,
    viagens: 1280,
    viagensProgramadas: 1280,
    passageirosPagantes: 10577,
    passageirosNaoPagantes: 31738,
    creditosVendidos: 4325,
    creditosUtilizados: 15305,
    diasOperacao: 1,
    diasPassageiros: 1,
    diasFinanceiro: 1,
  );
}
