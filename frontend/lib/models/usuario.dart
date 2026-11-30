/// Usuário logado, como a API devolve em /auth/login e /auth/me.
class Usuario {
  final String id;
  final String nome;
  final String email;

  /// 'gestor' ou 'fiscal'. Os dois têm o mesmo acesso hoje; o perfil só
  /// muda o que aparece na tela.
  final String perfil;

  const Usuario({
    required this.id,
    required this.nome,
    required this.email,
    required this.perfil,
  });

  factory Usuario.fromJson(Map<String, dynamic> json) => Usuario(
    id: json['id'] as String,
    nome: json['nome'] as String,
    email: json['email'] as String,
    perfil: json['perfil'] as String,
  );

  /// Usado para guardar o usuário no aparelho junto com o token.
  Map<String, dynamic> toJson() => {
    'id': id,
    'nome': nome,
    'email': email,
    'perfil': perfil,
  };

  /// Texto do perfil para a tela. Um perfil novo que o app ainda não conhece
  /// aparece como veio da API, em vez de quebrar.
  String get perfilDescricao => switch (perfil) {
    'gestor' => 'Gestor Municipal',
    'fiscal' => 'Fiscal Operacional',
    _ => perfil,
  };

  /// Iniciais para o avatar: primeira letra do primeiro e do último nome
  /// ("Luiza Gomes" → "LG"; "Fiscal de Transporte" → "FT").
  String get iniciais {
    final partes = nome.trim().split(RegExp(r'\s+'));
    if (partes.first.isEmpty) return '?';
    final primeira = partes.first[0];
    final ultima = partes.length > 1 ? partes.last[0] : '';
    return (primeira + ultima).toUpperCase();
  }
}
