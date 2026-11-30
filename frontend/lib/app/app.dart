import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/utils/feriados.dart';
import '../core/utils/periodo.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/detalhes/detalhes_screen.dart';
import '../screens/configuracoes/configuracoes_screen.dart';
import '../screens/login/login_screen.dart';
import '../screens/relatorio/relatorio_screen.dart';
import '../services/auth_service.dart';
import '../services/operacao_api.dart';
import '../widgets/common/erro_carregamento.dart';
import 'theme/app_theme.dart';

/// verificando: conferindo com a API o token salvo no aparelho (só ao abrir).
enum _EstadoSessao { verificando, deslogado, logado }

class SemobApp extends StatefulWidget {
  const SemobApp({super.key});

  @override
  State<SemobApp> createState() => _SemobAppState();
}

class _SemobAppState extends State<SemobApp> {
  String _selectedPeriod = 'hoje';
  DateTimeRange? _customRange;
  bool _isRefreshing = false;
  final AuthService _auth = AuthService();

  // late: o construtor usa _auth e _sessaoExpirada, que só existem depois que
  // o objeto foi criado. Com late, a OperacaoApi é criada no primeiro uso.
  late final OperacaoApi _api = OperacaoApi(
    token: () => _auth.token,
    onNaoAutorizado: _sessaoExpirada,
  );
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  _EstadoSessao _estado = _EstadoSessao.verificando;

  /// Mensagem que a tela de login mostra ao abrir ("Sessão expirada...").
  String? _mensagemLogin;

  /// Muda a cada logout. Uma busca que começou numa sessão e termina depois
  /// do logout compara o número e descarta o resultado, para não preencher a
  /// tela do próximo usuário com dados da sessão anterior.
  int _sessao = 0;

  DateTime? _ultimaData;

  /// Erro da busca da última data ou dos feriados (a primeira que falhar).
  String? _erroUltimaData;
  int _versaoDados = 0;

  @override
  void initState() {
    super.initState();
    // A busca de última data e feriados não roda mais aqui: todas as rotas de
    // dados exigem token, e ao abrir o app ainda não se sabe se há um válido.
    // Ela roda em _entrar, depois que a sessão foi confirmada.
    _restaurarSessao();
  }

  Future<void> _restaurarSessao() async {
    final ok = await _auth.restaurarSessao();
    if (!mounted) return;
    if (ok) {
      _entrar();
    } else {
      setState(() => _estado = _EstadoSessao.deslogado);
    }
  }

  /// Depois do login (ou da sessão restaurada): mostra o dashboard e só então
  /// busca os dados, já com o token.
  void _entrar() {
    setState(() {
      _estado = _EstadoSessao.logado;
      _mensagemLogin = null;
    });
    _carregarUltimaDataEFeriados();
  }

  /// Chamado pela OperacaoApi quando uma rota responde 401.
  void _sessaoExpirada() {
    _encerrarSessao(mensagem: 'Sessão expirada. Faça login novamente.');
  }

  /// Logout (pelo botão ou por 401): apaga a sessão, fecha as telas abertas
  /// por cima (configurações, relatório) e volta ao login com o estado do
  /// dashboard zerado.
  Future<void> _encerrarSessao({String? mensagem}) async {
    // O dashboard dispara várias buscas ao mesmo tempo; com o token vencido,
    // todas voltam 401 e chamam isto. Só a primeira faz o trabalho.
    if (_estado != _EstadoSessao.logado) return;

    _sessao++;
    _navigatorKey.currentState?.popUntil((rota) => rota.isFirst);
    setState(() {
      _estado = _EstadoSessao.deslogado;
      _mensagemLogin = mensagem;
      _selectedPeriod = 'hoje';
      _customRange = null;
      _selectedInvestigationType = null;
      _ultimaData = null;
      _erroUltimaData = null;
      _isRefreshing = false;
    });
    // Os widgets do dashboard e dos detalhes saem da árvore com a troca para
    // o login e levam junto os dados que tinham carregado. O próximo login
    // cria tudo do zero.
    await _auth.logout();
  }

  /// Busca a última data e os feriados. Devolve true se conseguiu os dois e
  /// uma data válida. Nenhuma tela aparece antes: _ultimaData só é preenchida
  /// aqui, depois que as duas respostas chegaram.
  Future<bool> _carregarUltimaDataEFeriados() async {
    final sessao = _sessao;
    try {
      // As duas buscas começam juntas (cada chamada já dispara a requisição) e
      // o Future.wait espera as duas: o tempo total é o da mais lenta, não a
      // soma. Se uma falhar, o Future.wait lança o erro dela, e cai no catch.
      final ultimaData = _api.ultimaData();
      final feriados = _api.feriados();
      await Future.wait([ultimaData, feriados]);

      // Já terminaram: estes awaits só pegam o valor, com o tipo certo (a lista
      // do Future.wait é List<Object>, e precisaria de cast).
      final resposta = await ultimaData;
      // A sessão acabou enquanto esperava: o resultado não é mais de ninguém.
      if (!mounted || sessao != _sessao) return false;
      definirFeriados(await feriados);

      setState(() {
        _ultimaData = resposta.ultimaData;
        _erroUltimaData = resposta.ultimaData == null
            ? 'O banco ainda não tem dados de operação.'
            : null;
      });
      return resposta.ultimaData != null;
    } on ApiException catch (e) {
      if (!mounted || sessao != _sessao) return false;
      setState(() => _erroUltimaData = e.mensagem);
      return false;
    }
  }

  String _dataReferenciaLabel() {
    final data = _ultimaData;
    return data == null
        ? 'Dados de referência: —'
        : 'Dados de referência: ${_formatDate(data)}';
  }

  /// Texto do selo do topo: a data de referência e, quando o período tem mais
  /// de um dia, o período também ("· Semana: 08/09 – 14/09"). Vem do mesmo
  /// _periodoConsulta que vai para a API, então o texto bate com os números.
  /// O relatório usa só _dataReferenciaLabel: ele já mostra o período à parte.
  String _textoSelo() {
    final data = _ultimaData;
    if (data == null) return _dataReferenciaLabel();

    final periodo = _periodoConsulta(data);
    if (periodo.inicio == periodo.fim) return _dataReferenciaLabel();

    final intervalo = '${_formatDate(periodo.inicio)} – ${_formatDate(periodo.fim)}';
    final nome = switch (_selectedPeriod) {
      'semana' => 'Semana: ',
      'mes' || 'mês' => 'Mês: ',
      // Personalizado: o intervalo sozinho já diz o que é.
      _ => '',
    };
    return '${_dataReferenciaLabel()} · $nome$intervalo';
  }

  InvestigationType? _selectedInvestigationType;

  double _textScale = 1.0;
  bool _isHighContrast = false;
  bool _isEnhancedFocus = false;

  void _openReport() {
    final ultimaData = _ultimaData;

    // Sem a última data não existe período: não inventa um.
    if (ultimaData == null) {
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(
            _erroUltimaData ?? 'Aguarde: os dados ainda estão carregando.',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    // Calculados aqui fora: a tela guarda o período de quando foi aberta.
    final periodo = _periodoConsulta(ultimaData);
    final dataReferencia = _dataReferenciaLabel();

    _navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => RelatorioScreen(
          api: _api,
          periodo: periodo,
          ultimaData: ultimaData,
          dataReferenceLabel: dataReferencia,
        ),
      ),
    );
  }

  void _openInvestigation(InvestigationType type) {
    setState(() {
      _selectedInvestigationType = type;
    });
  }

  void _backToDashboard() {
    setState(() {
      _selectedInvestigationType = null;
    });
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;

    setState(() => _isRefreshing = true);

    final ok = await _carregarUltimaDataEFeriados();

    // Se voltou 401, já estamos no login: nada de snackbar de "não foi
    // possível atualizar" por cima dele.
    if (!mounted || _estado != _EstadoSessao.logado) return;

    setState(() {
      _isRefreshing = false;
      if (ok) _versaoDados++;
    });

    _messengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Dados atualizados com sucesso.'
              : 'Não foi possível atualizar: $_erroUltimaData',
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _selectCustomPeriod(BuildContext dialogContext) async {
    final referencia = _ultimaData ?? DateTime.now();

    final initialRange =
        _customRange ??
        DateTimeRange(
          start: DateTime(
            referencia.year,
            referencia.month,
            referencia.day - 6,
          ),
          end: DateTime(referencia.year, referencia.month, referencia.day),
        );

    final range = await showDateRangePicker(
      context: dialogContext,
      firstDate: DateTime(2024),
      lastDate: _ultimaData ?? DateTime(referencia.year + 2),
      initialDateRange: initialRange,
      helpText: 'Selecione o período da operação',
      saveText: 'Aplicar',
      cancelText: 'Cancelar',
      confirmText: 'Aplicar',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: const Color(0xFF3D5D9A),
              surface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (range == null) return;

    setState(() {
      _customRange = range;
      _selectedPeriod = 'personalizado';
      _selectedInvestigationType = null;
    });
  }

  String _periodLabel() {
    switch (_selectedPeriod) {
      case 'semana':
        return 'Semana';
      case 'mes':
      case 'mês':
        return 'Mês';
      case 'personalizado':
        if (_customRange == null) return 'Personalizado';
        return '${_formatDate(_customRange!.start)} – ${_formatDate(_customRange!.end)}';
      default:
        return 'Hoje';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';
  }

  void _openSettings() {
    setState(() {
      _selectedInvestigationType = null;
    });

    _navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => ConfiguracoesScreen(
          textScale: _textScale,
          isHighContrast: _isHighContrast,
          isEnhancedFocus: _isEnhancedFocus,
          onTextScaleChange: (value) {
            setState(() => _textScale = value);
          },
          onToggleHighContrast: () {
            setState(() => _isHighContrast = !_isHighContrast);
          },
          onToggleEnhancedFocus: () {
            setState(() => _isEnhancedFocus = !_isEnhancedFocus);
          },
          onClose: () => _navigatorKey.currentState?.pop(),
          // A tela só abre com alguém logado: o "!" só satisfaz o tipo.
          usuario: _auth.usuario!,
          onLogout: _encerrarSessao,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = _isHighContrast
        ? AppTheme.highContrastTheme
        : AppTheme.lightTheme;

    return MaterialApp(
      title: 'SEMOB-SCS',
      scaffoldMessengerKey: _messengerKey,
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: theme,
      scrollBehavior: const AppScrollBehavior(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(_textScale)),
          child: child!,
        );
      },
      home: switch (_estado) {
        _EstadoSessao.verificando => const Scaffold(
          backgroundColor: AppColors.background,
          body: Center(child: CircularProgressIndicator()),
        ),
        _EstadoSessao.deslogado => LoginScreen(
          auth: _auth,
          mensagemInicial: _mensagemLogin,
          onLoginSuccess: _entrar,
        ),
        _EstadoSessao.logado => _buildShell(),
      },
    );
  }

  Widget _buildShell() {
    final isInvestigation = _selectedInvestigationType != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _InstitutionalHeader(
              onOpenReport: _openReport,
              showHomeControls: !isInvestigation,
              selectedPeriod: _selectedPeriod,
              customPeriodLabel: _periodLabel(),
              isRefreshing: _isRefreshing,
              onPeriodSelected: (period) {
                if (period == 'personalizado') {
                  return;
                }

                setState(() {
                  _selectedPeriod = period;
                  _customRange = null;
                  _selectedInvestigationType = null;
                });
              },
              onRefresh: _handleRefresh,
              onOpenCustomPeriod: (dialogContext) =>
                  _selectCustomPeriod(dialogContext),
              onOpenSettings: _openSettings,
              iniciaisUsuario: _auth.usuario?.iniciais ?? '',
            ),
            if (!isInvestigation) _buildSeloDataReferencia(),
            Expanded(
              // Os detalhes só abrem a partir de um cartão, ou seja, depois
              // que a última data já chegou; o "!= null" só satisfaz o tipo.
              child: isInvestigation && _ultimaData != null
                  ? DetalhesScreen(
                      api: _api,
                      periodo: _periodoConsulta(_ultimaData!),
                      ultimaData: _ultimaData!,
                      botaoInicial: _selectedPeriod,
                      customRange: _customRange,
                      type: _selectedInvestigationType,
                      onBack: _backToDashboard,
                    )
                  : _buildDashboard(),
            ),
          ],
        ),
      ),
    );
  }

  /// Selo com a data dos dados. Maior e alinhado à margem dos cards,
  /// já que agora é a única indicação de data na tela.
  Widget _buildSeloDataReferencia() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // Mesma margem lateral do dashboard (14 / 22 / 28).
        final margem = width < 600
            ? 14.0
            : width < 1000
            ? 22.0
            : 28.0;
        final fonte = width < 600 ? 13.0 : 15.0;

        return Padding(
          padding: EdgeInsets.only(top: 12, left: margem, right: margem),
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x06000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.event_note_rounded,
                    size: fonte + 3,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 7),
                  // Flexible: com o período junto, o texto pode não caber numa
                  // linha no celular. Assim ele quebra em vez de estourar.
                  Flexible(
                    child: Text(
                      _textoSelo(),
                      style: TextStyle(
                        fontSize: fonte,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDashboard() {
    final ultimaData = _ultimaData;

    if (ultimaData == null) {
      if (_erroUltimaData == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return ErroCarregamento(
        mensagem: _erroUltimaData!,
        onTentarNovamente: () {
          setState(() => _erroUltimaData = null);
          _carregarUltimaDataEFeriados();
        },
      );
    }

    return DashboardScreen(
      api: _api,
      periodo: _periodoConsulta(ultimaData),
      versaoDados: _versaoDados,
      isRefreshing: _isRefreshing,
      onOpenInvestigation: _openInvestigation,
    );
  }

  /// Dashboard e detalhes pedem à API exatamente o mesmo período.
  PeriodoConsulta _periodoConsulta(DateTime ultimaData) => periodoDaConsulta(
    botao: _selectedPeriod,
    ultimaData: ultimaData,
    personalizado: _customRange,
  );
}

class _InstitutionalHeader extends StatelessWidget {
  static const _headerButtonColor = Color(0xFF5273B0);

  final bool showHomeControls;
  final String selectedPeriod;
  final String customPeriodLabel;
  final bool isRefreshing;
  final ValueChanged<String> onPeriodSelected;
  final VoidCallback onRefresh;
  final ValueChanged<BuildContext> onOpenCustomPeriod;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenReport;
  final String iniciaisUsuario;

  const _InstitutionalHeader({
    required this.showHomeControls,
    required this.selectedPeriod,
    required this.customPeriodLabel,
    required this.isRefreshing,
    required this.onPeriodSelected,
    required this.onRefresh,
    required this.onOpenCustomPeriod,
    required this.onOpenSettings,
    required this.onOpenReport,
    required this.iniciaisUsuario,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        minHeight: screenWidth >= 2200
            ? 116
            : screenWidth >= 1600
            ? 96
            : 82,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth < 600 ? 12 : (screenWidth < 1000 ? 16 : 24),
        vertical: 12,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF3D5D9A),
        boxShadow: [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 1180;

          if (compact) {
            return _buildCompactHeader(context, screenWidth);
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildLogo(
                alturaImagem: screenWidth >= 2200 ? 78 : 68,
                larguraMaxima: screenWidth >= 2200 ? 540 : 470,
              ),
              const SizedBox(width: 24),
              Container(
                width: 1,
                height: 60,
                color: Colors.white.withValues(alpha: 0.28),
              ),
              const Spacer(),
              if (showHomeControls) ...[
                _buildControls(context),
                const SizedBox(width: 12),
              ],
              _buildProfileSettingsButton(),
            ],
          );
        },
      ),
    );
  }

  /// Logo sobre fundo branco (contraste com o azul) e com tamanho por tela.
  /// A altura manda; a largura acompanha a proporção da imagem, limitada
  /// por [larguraMaxima] para não empurrar os botões.
  Widget _buildLogo({
    required double alturaImagem,
    required double larguraMaxima,
  }) {
    const recorteLargura = 434.0;
    const recorteAltura = 66.0;
    final larguraInterna = larguraMaxima - alturaImagem * 0.5;
    final escala = larguraInterna / recorteLargura;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: larguraMaxima),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: alturaImagem * 0.25,
          vertical: alturaImagem * 0.15,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: ClipRect(
          child: Image.asset(
            'assets/images/logo_semob_scs.png',
            width: larguraInterna,
            height: recorteAltura * escala,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    );
  }

  Widget _buildControls(BuildContext context, {bool compact = false}) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final controlHeight = screenWidth >= 2200
        ? 62.0
        : screenWidth >= 1600
        ? 54.0
        : 42.0;
    final actionWidth = screenWidth >= 2200
        ? 168.0
        : screenWidth >= 1600
        ? 148.0
        : compact
        ? 132.0
        : 122.0;
    final iconSize = screenWidth >= 2200
        ? 32.0
        : screenWidth >= 1600
        ? 26.0
        : 18.0;
    final labelSize = screenWidth >= 2200
        ? 23.0
        : screenWidth >= 1600
        ? 18.0
        : 14.0;

    return Wrap(
      spacing: compact ? 8 : 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: compact ? WrapAlignment.start : WrapAlignment.end,
      children: [
        _periodSelector(context),
        OutlinedButton.icon(
          onPressed: onRefresh,
          icon: isRefreshing
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Icon(Icons.refresh_rounded, size: iconSize),
          label: Text(
            'Atualizar',
            style: TextStyle(fontSize: labelSize, fontWeight: FontWeight.w800),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: _headerButtonColor,
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white, width: 1.2),
            minimumSize: Size(actionWidth, controlHeight),
            fixedSize: Size(actionWidth, controlHeight),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: onOpenReport,
          icon: Icon(Icons.description_outlined, size: iconSize),
          label: Text(
            'Relatório',
            style: TextStyle(fontSize: labelSize, fontWeight: FontWeight.w800),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: _headerButtonColor,
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white, width: 1.2),
            minimumSize: Size(actionWidth, controlHeight),
            fixedSize: Size(actionWidth, controlHeight),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProfileSettingsButton({bool compact = false}) {
    return Tooltip(
      message: 'Perfil e Configurações',
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onOpenSettings,
          customBorder: const CircleBorder(),
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 1.5,
              ),
            ),
            child: Text(
              iniciaisUsuario,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactHeader(BuildContext context, double screenWidth) {
    // Logo um pouco menor no celular, média no tablet/notebook pequeno.
    final alturaLogo = screenWidth < 600 ? 52.0 : 62.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: _buildLogo(
                  alturaImagem: alturaLogo,
                  larguraMaxima: screenWidth < 600 ? 310 : 410,
                ),
              ),
            ),
            if (showHomeControls)
              IconButton(
                tooltip: 'Gerar relatório',
                onPressed: onOpenReport,
                icon: const Icon(
                  Icons.description_outlined,
                  color: Colors.white,
                ),
              ),
            const SizedBox(width: 6),
            _buildProfileSettingsButton(compact: true),
          ],
        ),
        if (showHomeControls) ...[
          const SizedBox(height: 10),
          // Em telas pequenas, os controles quebram em linhas em vez de
          // exigir rolagem horizontal para encontrar os botões.
          _buildControls(context, compact: true),
        ],
      ],
    );
  }

  Widget _periodSelector(BuildContext context) {
    final options = const [
      ('hoje', 'Hoje'),
      ('semana', 'Semana'),
      ('mes', 'Mês'),
      ('personalizado', 'Personalizado'),
    ];

    final screenWidth = MediaQuery.sizeOf(context).width;
    final optionWidth = screenWidth >= 2200
        ? 190.0
        : screenWidth >= 1600
        ? 150.0
        : screenWidth < 360
        ? 66.0
        : screenWidth < 430
        ? 74.0
        : screenWidth < 600
        ? 82.0
        : screenWidth < 900
        ? 92.0
        : 108.0;

    final controlHeight = screenWidth >= 2200
        ? 82.0
        : screenWidth >= 1600
        ? 66.0
        : 42.0;
    final optionHeight = controlHeight - 6;
    final fontSize = screenWidth >= 2200
        ? 17.0
        : screenWidth >= 1600
        ? 15.0
        : screenWidth < 360
        ? 11.5
        : 12.5;

    return Container(
      height: controlHeight,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _headerButtonColor,
        borderRadius: BorderRadius.circular(11),
        border: const Border.fromBorderSide(
          BorderSide(color: Colors.white, width: 1.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options.map((option) {
          final selected = selectedPeriod == option.$1;

          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              if (option.$1 == 'personalizado') {
                onOpenCustomPeriod(context);
              } else {
                onPeriodSelected(option.$1);
              }
            },
            child: Container(
              width: optionWidth,
              height: optionHeight,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? Colors.white : _headerButtonColor,
                borderRadius: BorderRadius.circular(8),
                border: selected
                    ? null
                    : Border.all(color: Colors.white.withValues(alpha: 0.25)),
              ),
              child: Text(
                selected && option.$1 == 'personalizado'
                    ? customPeriodLabel
                    : option.$2,
                maxLines: 2,
                softWrap: true,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? const Color(0xFF3D5D9A) : Colors.white,
                  fontSize: fontSize,
                  fontWeight: selected ? FontWeight.w900 : FontWeight.w800,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}
