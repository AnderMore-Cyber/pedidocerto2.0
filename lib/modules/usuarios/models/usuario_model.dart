import '../../sistema/modulo_sistema.dart';

const _usuarioModelFotoPerfilUnset = Object();
const _usuarioPushModsUnset = Object();

class UsuarioModel {
  final String? id;
  final String nome;
  final DateTime? nascimento;
  final String? documento;
  final String? contato;
  final String? matricula;
  final DateTime? dataPosse;
  final String? regimeContrato;
  final String? dga;
  final DateTime? dataVencimentoContrato;
  final String? cargaHoraria;
  final String? escolaridade;
  final String? formacao;
  final String? email;
  final String? unidadeLotacao;
  final String? setorLotacao;
  final String? situacao;
  final String? cargo;

  /// Caminho no bucket `fotos-perfil` (ex.: `{userId}/foto.jpg`). Exibição via URL pública.
  final String? fotoPerfilPath;

  /// Perfil no sistema: 'pendente_aprovacao' | 'usuario' | 'administrador'
  final String? perfilSistema;

  /// Módulos liberados após aprovação (ex.: sigma_h, projetos_ses).
  final List<String> modulosLiberados;

  /// Pedidos de adesão a módulos do portal (Macro Sigma-H, SES-MT) ainda não liberados.
  final List<String> modulosSolicitados;

  final bool adminModuloProjetos;
  final bool adminModuloJuridica;
  final bool adminModuloPessoas;

  /// Visão integral (gerente) no módulo SisLiminar — atribuído em Configurações do módulo.
  final bool sisLiminarGerenteModulo;

  /// Visão integral (administrativo) no SisLiminar — atribuído no servidor; não exclui liminares.
  final bool sisLiminarAdministrativoModulo;

  /// Alta gestão: visão integral no SisLiminar (como administrador do módulo para fins operacionais).
  final bool sisLiminarAltaGestaoModulo;

  /// Convidado: acesso ao dashboard do SisLiminar em modo somente leitura.
  final bool sisLiminarConvidadoModulo;

  /// Módulos do portal para os quais o usuário aceita Web Push (`null` = todos, padrão legado).
  final List<String>? pushNotificationModulos;

  /// Registo no banco (ex.: coluna `created_at` do Supabase). Ordenação da lista de administradores.
  final DateTime? criadoEm;

  UsuarioModel({
    this.id,
    required this.nome,
    this.nascimento,
    this.documento,
    this.contato,
    this.matricula,
    this.dataPosse,
    this.regimeContrato,
    this.dga,
    this.dataVencimentoContrato,
    this.cargaHoraria,
    this.escolaridade,
    this.formacao,
    this.email,
    this.unidadeLotacao,
    this.setorLotacao,
    this.situacao,
    this.cargo,
    this.fotoPerfilPath,
    this.perfilSistema,
    this.modulosLiberados = const [],
    this.modulosSolicitados = const [],
    this.adminModuloProjetos = false,
    this.adminModuloJuridica = false,
    this.adminModuloPessoas = false,
    this.sisLiminarGerenteModulo = false,
    this.sisLiminarAdministrativoModulo = false,
    this.sisLiminarAltaGestaoModulo = false,
    this.sisLiminarConvidadoModulo = false,
    this.pushNotificationModulos,
    this.criadoEm,
  });

  static List<String> _listaDeJson(dynamic v) {
    if (v == null) return [];
    if (v is List) {
      return v.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
    }
    return [];
  }

  /// Só o que está em `modulos_liberados` no banco; cada módulo é liberado após solicitação e aprovação.
  static List<String> _modulosLiberadosFromJson(Map<String, dynamic> json) {
    return _listaDeJson(json['modulos_liberados']);
  }

  static List<String>? _pushNotificationModulosFromJson(dynamic v) {
    if (v == null) return null;
    if (v is List) {
      return v.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
    }
    return null;
  }

  static DateTime? _criadoDeJson(Map<String, dynamic> json) {
    for (final k in <String>['created_at', 'criado_em', 'criadoEm']) {
      final v = json[k];
      if (v is String) {
        return DateTime.tryParse(v);
      }
    }
    return null;
  }

  factory UsuarioModel.fromJson(Map<String, dynamic> json) {
    return UsuarioModel(
      id: json['id'] as String?,
      nome: json['nome'] as String,
      nascimento: json['nascimento'] != null
          ? DateTime.parse(json['nascimento'] as String)
          : null,
      documento: json['documento'] as String?,
      contato: json['contato'] as String?,
      matricula: json['matricula'] as String?,
      dataPosse: json['data_posse'] != null
          ? DateTime.parse(json['data_posse'] as String)
          : null,
      regimeContrato: json['regime_contrato'] as String?,
      dga: json['dga'] as String?,
      dataVencimentoContrato: json['data_vencimento_contrato'] != null
          ? DateTime.parse(json['data_vencimento_contrato'] as String)
          : null,
      cargaHoraria: json['carga_horaria'] as String?,
      escolaridade: json['escolaridade'] as String?,
      formacao: json['formacao'] as String?,
      email: json['email'] as String?,
      unidadeLotacao: json['unidade_lotacao'] as String?,
      setorLotacao: json['setor_lotacao'] as String?,
      situacao: json['situacao'] as String?,
      cargo: json['cargo'] as String?,
      fotoPerfilPath: json['foto_perfil'] as String?,
      perfilSistema: json['perfil_sistema'] as String?,
      modulosLiberados: _modulosLiberadosFromJson(json),
      modulosSolicitados: _listaDeJson(json['modulos_solicitados']),
      adminModuloProjetos: json['admin_modulo_projetos'] == true,
      adminModuloJuridica: json['admin_modulo_juridica'] == true,
      adminModuloPessoas: json['admin_modulo_pessoas'] == true,
      sisLiminarGerenteModulo: json['sis_liminar_gerente_modulo'] == true,
      sisLiminarAdministrativoModulo:
          json['sis_liminar_administrativo_modulo'] == true,
      sisLiminarAltaGestaoModulo:
          json['sis_liminar_alta_gestao_modulo'] == true,
      sisLiminarConvidadoModulo:
          json['sis_liminar_convidado_modulo'] == true,
      pushNotificationModulos:
          _pushNotificationModulosFromJson(json['push_notification_modulos']),
      criadoEm: _criadoDeJson(json),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'nome': nome,
      'nascimento': nascimento?.toIso8601String().split('T')[0],
      'documento': documento,
      'contato': contato,
      'matricula': matricula,
      'data_posse': dataPosse?.toIso8601String().split('T')[0],
      'regime_contrato': regimeContrato,
      'dga': dga,
      'data_vencimento_contrato':
          dataVencimentoContrato?.toIso8601String().split('T')[0],
      'carga_horaria': cargaHoraria,
      'escolaridade': escolaridade,
      'formacao': formacao,
      'email': email,
      'unidade_lotacao': unidadeLotacao,
      'setor_lotacao': setorLotacao,
      'situacao': situacao ?? 'Ativo',
      'cargo': cargo,
      'foto_perfil': fotoPerfilPath,
      if (perfilSistema != null) 'perfil_sistema': perfilSistema,
      'modulos_liberados': modulosLiberados,
      'modulos_solicitados': modulosSolicitados,
      'admin_modulo_projetos': adminModuloProjetos,
      'admin_modulo_juridica': adminModuloJuridica,
      'admin_modulo_pessoas': adminModuloPessoas,
      'sis_liminar_gerente_modulo': sisLiminarGerenteModulo,
      'sis_liminar_administrativo_modulo': sisLiminarAdministrativoModulo,
      'sis_liminar_alta_gestao_modulo': sisLiminarAltaGestaoModulo,
      'sis_liminar_convidado_modulo': sisLiminarConvidadoModulo,
      'push_notification_modulos': pushNotificationModulos,
    };
  }

  UsuarioModel copyWith({
    String? id,
    String? nome,
    DateTime? nascimento,
    String? documento,
    String? contato,
    String? matricula,
    DateTime? dataPosse,
    String? regimeContrato,
    String? dga,
    DateTime? dataVencimentoContrato,
    String? cargaHoraria,
    String? escolaridade,
    String? formacao,
    String? email,
    String? unidadeLotacao,
    String? setorLotacao,
    String? situacao,
    String? cargo,
    Object? fotoPerfilPath = _usuarioModelFotoPerfilUnset,
    String? perfilSistema,
    List<String>? modulosLiberados,
    List<String>? modulosSolicitados,
    bool? adminModuloProjetos,
    bool? adminModuloJuridica,
    bool? adminModuloPessoas,
    bool? sisLiminarGerenteModulo,
    bool? sisLiminarAdministrativoModulo,
    bool? sisLiminarAltaGestaoModulo,
    bool? sisLiminarConvidadoModulo,
    Object? pushNotificationModulos = _usuarioPushModsUnset,
    DateTime? criadoEm,
  }) {
    return UsuarioModel(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      nascimento: nascimento ?? this.nascimento,
      documento: documento ?? this.documento,
      contato: contato ?? this.contato,
      matricula: matricula ?? this.matricula,
      dataPosse: dataPosse ?? this.dataPosse,
      regimeContrato: regimeContrato ?? this.regimeContrato,
      dga: dga ?? this.dga,
      dataVencimentoContrato:
          dataVencimentoContrato ?? this.dataVencimentoContrato,
      cargaHoraria: cargaHoraria ?? this.cargaHoraria,
      escolaridade: escolaridade ?? this.escolaridade,
      formacao: formacao ?? this.formacao,
      email: email ?? this.email,
      unidadeLotacao: unidadeLotacao ?? this.unidadeLotacao,
      setorLotacao: setorLotacao ?? this.setorLotacao,
      situacao: situacao ?? this.situacao,
      cargo: cargo ?? this.cargo,
      fotoPerfilPath: identical(fotoPerfilPath, _usuarioModelFotoPerfilUnset)
          ? this.fotoPerfilPath
          : fotoPerfilPath as String?,
      perfilSistema: perfilSistema ?? this.perfilSistema,
      modulosLiberados: modulosLiberados ?? this.modulosLiberados,
      modulosSolicitados: modulosSolicitados ?? this.modulosSolicitados,
      adminModuloProjetos: adminModuloProjetos ?? this.adminModuloProjetos,
      adminModuloJuridica: adminModuloJuridica ?? this.adminModuloJuridica,
      adminModuloPessoas: adminModuloPessoas ?? this.adminModuloPessoas,
      sisLiminarGerenteModulo:
          sisLiminarGerenteModulo ?? this.sisLiminarGerenteModulo,
      sisLiminarAdministrativoModulo: sisLiminarAdministrativoModulo ??
          this.sisLiminarAdministrativoModulo,
      sisLiminarAltaGestaoModulo:
          sisLiminarAltaGestaoModulo ?? this.sisLiminarAltaGestaoModulo,
      sisLiminarConvidadoModulo:
          sisLiminarConvidadoModulo ?? this.sisLiminarConvidadoModulo,
      pushNotificationModulos: identical(pushNotificationModulos, _usuarioPushModsUnset)
          ? this.pushNotificationModulos
          : pushNotificationModulos as List<String>?,
      criadoEm: criadoEm ?? this.criadoEm,
    );
  }

  bool get isPendenteAprovacao => perfilSistema == 'pendente_aprovacao';
  bool get isAdministrador => perfilSistema == 'administrador';

  /// Acesso ao portal bloqueado (ex.: administrador desativou o cadastro).
  bool get isAcessoDesativado {
    final s = (situacao ?? 'Ativo').trim().toLowerCase();
    return s == 'inativo' || s == 'desativado';
  }

  /// Cadastro analisado no Macro Sigma-H (não está em `pendente_aprovacao`).
  bool get cadastroAprovadoNoSistema => !isPendenteAprovacao;

  /// Assessores em liminares: cadastro aprovado no Macro Sigma-H **e** acesso ao módulo Gestão Jurídica
  /// (solicitação em Meus dados + liberação pelo administrador do módulo, ou perfil admin do módulo).
  bool get podeSerAssessorLiminares =>
      cadastroAprovadoNoSistema &&
      (id != null && id!.isNotEmpty) &&
      temAcessoModulo(ModuloSistema.juridicaSes);

  /// Administradores globais e administradores do módulo podem abrir o bloco correspondente.
  bool temAcessoModulo(String moduloId) {
    if (isAdministrador &&
        ModuloSistema.todosModulosPortal.contains(moduloId)) {
      return true;
    }
    if (ModuloSistema.todosModulosPortal.contains(moduloId) &&
        ehAdministradorModulo(moduloId)) {
      return true;
    }
    return modulosLiberados.contains(moduloId);
  }

  /// Administrador global (Macro Sigma-H) ou admin específico do módulo.
  bool ehAdministradorModulo(String moduloId) {
    if (moduloId == ModuloSistema.sigmaH) return isAdministrador;
    switch (moduloId) {
      case ModuloSistema.projetosSes:
        return adminModuloProjetos;
      case ModuloSistema.juridicaSes:
        return adminModuloJuridica;
      case ModuloSistema.pessoasSes:
        return adminModuloPessoas;
      default:
        return false;
    }
  }

  /// Aprova o cadastro como usuário ativo. Não altera [modulosLiberados]; cada módulo é solicitado e aprovado à parte.
  UsuarioModel comCadastroUsuarioAprovado() {
    return copyWith(perfilSistema: 'usuario');
  }

  /// Aprova cadastro e coloca em [modulosLiberados] os módulos selecionados; retira de [modulosSolicitados].
  UsuarioModel comCadastroUsuarioAprovadoComModulos(Set<String> modulosIds) {
    final libs = List<String>.from(modulosLiberados);
    final sols = List<String>.from(modulosSolicitados);
    for (final m in modulosIds) {
      if (!ModuloSistema.todosModulosPortal.contains(m)) continue;
      if (!libs.contains(m)) libs.add(m);
      sols.remove(m);
    }
    return copyWith(
      perfilSistema: 'usuario',
      modulosLiberados: libs,
      modulosSolicitados: sols,
    );
  }

  /// Verdadeiro se o usuário pertence ao Gabinete do Secretário Adjunto de Gestão Hospitalar
  /// (identificado pelo setor de lotação).
  bool get ehDoGabineteGestaoHospitalar {
    final setor = setorLotacao?.toLowerCase() ?? '';
    return setor.contains('gabinete') &&
        (setor.contains('gestão hospitalar') || setor.contains('gestao hospitalar'));
  }
}
