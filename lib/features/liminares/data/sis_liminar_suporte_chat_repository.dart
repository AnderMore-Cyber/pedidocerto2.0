import '../../../modules/usuarios/models/usuario_model.dart';
import '../domain/sis_liminar_suporte_mensagem.dart';

/// Filtro opcional para pesquisa avançada no histórico do chat de suporte.
class SisLiminarSuporteFiltroAvancado {
  const SisLiminarSuporteFiltroAvancado({
    this.textoContem,
    this.autorNomeContem,
    this.matriculaContem,
    this.desde,
    this.ate,
    this.apenasMensagensAdmin,
  });

  final String? textoContem;
  final String? autorNomeContem;
  final String? matriculaContem;
  final DateTime? desde;
  final DateTime? ate;
  final bool? apenasMensagensAdmin;

  bool get temAlgum =>
      (textoContem != null && textoContem!.trim().isNotEmpty) ||
      (autorNomeContem != null && autorNomeContem!.trim().isNotEmpty) ||
      (matriculaContem != null && matriculaContem!.trim().isNotEmpty) ||
      desde != null ||
      ate != null ||
      apenasMensagensAdmin != null;
}

abstract class SisLiminarSuporteChatRepository {
  List<SisLiminarSuporteMensagem> get mensagens;

  void addListener(void Function() listener);
  void removeListener(void Function() listener);

  Future<void> enviarTexto(String textoBruto, {required UsuarioModel usuario});

  /// Lista ordenada do mais recente ao mais antigo, após filtros.
  List<SisLiminarSuporteMensagem> listarFiltrado({
    SisLiminarSuporteFiltroAvancado? filtro,
  });
}

bool _contemNorm(String? hay, String? needle) {
  if (needle == null || needle.trim().isEmpty) return true;
  if (hay == null) return false;
  return hay.toLowerCase().contains(needle.trim().toLowerCase());
}

/// Armazenamento em memória (sessão). Persistência em banco: migração
/// `sis_liminar_suporte_mensagens` + repositório Supabase futuro.
class SisLiminarSuporteChatRepositoryMemory extends SisLiminarSuporteChatRepository {
  final List<SisLiminarSuporteMensagem> _lista = [];
  final List<void Function()> _listeners = [];
  int _seq = 0;

  @override
  List<SisLiminarSuporteMensagem> get mensagens => List.unmodifiable(_lista);

  @override
  void addListener(void Function() listener) => _listeners.add(listener);

  @override
  void removeListener(void Function() listener) => _listeners.remove(listener);

  void _notify() {
    for (final l in List<void Function()>.from(_listeners)) {
      l();
    }
  }

  @override
  Future<void> enviarTexto(String textoBruto, {required UsuarioModel usuario}) async {
    final t = textoBruto.trim();
    if (t.isEmpty) return;
    final admin = usuario.isAdministrador == true || usuario.adminModuloJuridica == true;
    final agora = DateTime.now().toUtc();
    _seq++;
    _lista.add(
      SisLiminarSuporteMensagem(
        id: 'sup-mem-${agora.microsecondsSinceEpoch}-$_seq',
        criadoEm: agora,
        autorNome: usuario.nome.trim().isEmpty ? 'Usuário' : usuario.nome.trim(),
        autorMatricula: usuario.matricula?.trim().isNotEmpty == true
            ? usuario.matricula!.trim()
            : null,
        autorId: usuario.id,
        texto: t,
        ehRespostaAdministrador: admin,
      ),
    );
    _lista.sort((a, b) => b.criadoEm.compareTo(a.criadoEm));
    _notify();
  }

  @override
  List<SisLiminarSuporteMensagem> listarFiltrado({
    SisLiminarSuporteFiltroAvancado? filtro,
  }) {
    var out = List<SisLiminarSuporteMensagem>.from(_lista);
    final f = filtro;
    if (f == null || !f.temAlgum) {
      out.sort((a, b) => b.criadoEm.compareTo(a.criadoEm));
      return out;
    }
    if (f.apenasMensagensAdmin == true) {
      out = out.where((m) => m.ehRespostaAdministrador).toList();
    }
    if (f.desde != null) {
      final d = f.desde!.toUtc();
      out = out.where((m) => !m.criadoEm.isBefore(d)).toList();
    }
    if (f.ate != null) {
      final d = f.ate!.toUtc();
      final fim = DateTime.utc(d.year, d.month, d.day, 23, 59, 59, 999);
      out = out.where((m) => !m.criadoEm.isAfter(fim)).toList();
    }
    if (f.textoContem != null && f.textoContem!.trim().isNotEmpty) {
      out = out.where((m) => _contemNorm(m.texto, f.textoContem)).toList();
    }
    if (f.autorNomeContem != null && f.autorNomeContem!.trim().isNotEmpty) {
      out = out.where((m) => _contemNorm(m.autorNome, f.autorNomeContem)).toList();
    }
    if (f.matriculaContem != null && f.matriculaContem!.trim().isNotEmpty) {
      out = out
          .where((m) => _contemNorm(m.autorMatricula, f.matriculaContem))
          .toList();
    }
    out.sort((a, b) => b.criadoEm.compareTo(a.criadoEm));
    return out;
  }
}
