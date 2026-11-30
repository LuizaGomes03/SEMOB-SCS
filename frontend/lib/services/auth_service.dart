import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/api_config.dart';
import '../models/usuario.dart';
import 'operacao_api.dart';

/// Guarda quem está logado e o token que prova isso para a API.
///
/// O token e o usuário ficam salvos no aparelho (shared_preferences): ao abrir
/// o app de novo, a sessão é restaurada sem pedir a senha, até o token vencer.
class AuthService {
  AuthService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _chaveToken = 'auth_token';
  static const _chaveUsuario = 'auth_usuario';

  String? _token;
  Usuario? _usuario;

  /// null quando ninguém está logado. A OperacaoApi lê daqui a cada chamada.
  String? get token => _token;
  Usuario? get usuario => _usuario;

  /// Faz login e salva a sessão. Lança ApiException com a mensagem da API
  /// ("E-mail ou senha inválidos.") ou com o erro de conexão.
  Future<Usuario> login(String email, String senha) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/auth/login');
    final corpo = await requisitarApi(
      _client.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email.trim(), 'senha': senha}),
      ),
      uri,
    ) as Map<String, dynamic>;

    final usuario = Usuario.fromJson(corpo['usuario'] as Map<String, dynamic>);
    await _salvar(corpo['token'] as String, usuario);
    return usuario;
  }

  /// Chamado ao abrir o app. Devolve true se havia sessão salva e ela continua
  /// valendo. Quem decide se o token vale é a API (GET /auth/me): o app não tem
  /// o segredo para conferir a assinatura e nem deve confiar só na data.
  Future<bool> restaurarSessao() async {
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      // Sem acesso ao armazenamento (acontece nos testes de widget, por
      // exemplo): trata como "sem sessão" e mostra o login.
      return false;
    }

    final token = prefs.getString(_chaveToken);
    final usuarioSalvo = prefs.getString(_chaveUsuario);
    if (token == null || usuarioSalvo == null) return false;

    _token = token;
    _usuario = Usuario.fromJson(
      jsonDecode(usuarioSalvo) as Map<String, dynamic>,
    );

    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/auth/me');
      final corpo = await requisitarApi(
        _client.get(uri, headers: {'Authorization': 'Bearer $token'}),
        uri,
      ) as Map<String, dynamic>;
      // Atualiza com o que o banco diz agora (o nome pode ter mudado no seed).
      await _salvar(token, Usuario.fromJson(corpo));
      return true;
    } on ApiException catch (e) {
      // 401: token vencido ou inválido. A sessão salva não serve mais.
      if (e.statusCode == 401) {
        await logout();
        return false;
      }
      // Qualquer outro erro (API desligada, sem internet, 500) não prova que o
      // token é ruim: mantém a sessão. O dashboard mostra o erro de conexão com
      // "Tentar novamente", e se o token tiver vencido, a primeira chamada que
      // funcionar vai dar 401 e voltar para o login.
      return true;
    }
  }

  /// Apaga a sessão da memória e do aparelho. Não chama a API: o JWT não fica
  /// registrado no servidor, então não há o que "desligar" lá.
  Future<void> logout() async {
    _token = null;
    _usuario = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_chaveToken);
      await prefs.remove(_chaveUsuario);
    } catch (_) {
      // Sem armazenamento, só havia a sessão em memória, e ela já foi apagada.
    }
  }

  Future<void> _salvar(String token, Usuario usuario) async {
    _token = token;
    _usuario = usuario;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_chaveToken, token);
      await prefs.setString(_chaveUsuario, jsonEncode(usuario.toJson()));
    } catch (_) {
      // Se não der para gravar, o login vale só enquanto o app estiver aberto:
      // melhor que recusar um login que a API aceitou.
    }
  }
}
