import 'package:flutter/material.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';

Future<({Map<int, String> assessorPorPasta, Set<int> definirDepois})?>
    showDirecionarAssessoresPastasDialog(
  BuildContext context, {
  required Set<PastaAssessoramentoRef> pastas,
  required List<LiminarSetor> setores,
  Map<int, String>? assessorInicialPorPasta,
  Set<int>? definirDepoisInicial,
}) async {
  final usuarios = await UsuarioRepository().getUsuarios();
  if (!context.mounted) return null;
  final ordenadas = LiminarPastasCatalog.todasOrdenadas()
      .where((r) => pastas.contains(r))
      .toList();

  LiminarSetor? setorDaPasta(PastaAssessoramentoRef p) {
    for (final s in setores) {
      if (s.ativo && s.assessoramentoPasta == p.numero) return s;
    }
    return null;
  }

  return showDialog<
      ({Map<int, String> assessorPorPasta, Set<int> definirDepois})>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      return _DirecionarAssessoresPastasBody(
        pastasOrdenadas: ordenadas,
        usuarios: usuarios,
        setoresCatalogo: setores,
        setorDaPasta: setorDaPasta,
        assessorInicialPorPasta: assessorInicialPorPasta,
        definirDepoisInicial: definirDepoisInicial,
      );
    },
  );
}

class _DirecionarAssessoresPastasBody extends StatefulWidget {
  const _DirecionarAssessoresPastasBody({
    required this.pastasOrdenadas,
    required this.usuarios,
    required this.setoresCatalogo,
    required this.setorDaPasta,
    this.assessorInicialPorPasta,
    this.definirDepoisInicial,
  });

  final List<PastaAssessoramentoRef> pastasOrdenadas;
  final List<UsuarioModel> usuarios;
  final List<LiminarSetor> setoresCatalogo;
  final LiminarSetor? Function(PastaAssessoramentoRef p) setorDaPasta;
  final Map<int, String>? assessorInicialPorPasta;
  final Set<int>? definirDepoisInicial;

  @override
  State<_DirecionarAssessoresPastasBody> createState() =>
      _DirecionarAssessoresPastasBodyState();
}

class _DirecionarAssessoresPastasBodyState
    extends State<_DirecionarAssessoresPastasBody> {
  late final Map<int, bool> _definirDepois;
  late final Map<int, String?> _selecionado;

  @override
  void initState() {
    super.initState();
    _definirDepois = {};
    _selecionado = {};
    for (final p in widget.pastasOrdenadas) {
      final n = p.numero;
      final setor = widget.setorDaPasta(p);
      final ids = setor?.assessoresPastaUsuarioIds ?? const <String>[];
      var dep = widget.definirDepoisInicial?.contains(n) == true;
      if (ids.isEmpty) dep = true;
      _definirDepois[n] = dep;
      if (dep) {
        _selecionado[n] = null;
      } else {
        final ini = widget.assessorInicialPorPasta?[n]?.trim();
        _selecionado[n] = (ini != null && ini.isNotEmpty) ? ini : null;
      }
    }
  }

  String _nomeUsuario(String? id) {
    if (id == null || id.isEmpty) return '';
    for (final u in widget.usuarios) {
      if (u.id == id) return u.nome;
    }
    return id;
  }

  bool _valido() {
    for (final p in widget.pastasOrdenadas) {
      final n = p.numero;
      if (_definirDepois[n] == true) continue;
      final setor = widget.setorDaPasta(p);
      final ids = setor?.assessoresPastaUsuarioIds ?? const <String>[];
      if (ids.isEmpty) return false;
      final s = _selecionado[n]?.trim();
      if (s == null || s.isEmpty) return false;
    }
    return true;
  }

  void _confirmar() {
    final map = <int, String>{};
    final dep = <int>{};
    for (final p in widget.pastasOrdenadas) {
      final n = p.numero;
      if (_definirDepois[n] == true) {
        dep.add(n);
      } else {
        final id = _selecionado[n]?.trim();
        if (id != null && id.isNotEmpty) {
          map[n] = id;
        }
      }
    }
    Navigator.of(context).pop((assessorPorPasta: map, definirDepois: dep));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      backgroundColor: Colors.white,
      title: const Text('Direcionar assessores por pasta'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'A liminar cita uma ou mais pastas de assessoramento. Indique quem acompanha cada pasta '
                'ou use «Definir depois» quando ainda não houver assessor cadastrado na pasta.',
                style: TextStyle(
                    fontSize: 13, height: 1.35, color: Colors.grey.shade800),
              ),
              const SizedBox(height: 16),
              for (final p in widget.pastasOrdenadas) ...[
                _blocoPasta(p, theme),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _valido() ? _confirmar : null,
          style: FilledButton.styleFrom(
            backgroundColor: SisLiminarTheme.primaryBlue,
            foregroundColor: Colors.white,
          ),
          child: const Text('Confirmar e salvar'),
        ),
      ],
    );
  }

  String? _valorDropdownValido(PastaAssessoramentoRef p) {
    final n = p.numero;
    if (_definirDepois[n] == true) return null;
    final setor = widget.setorDaPasta(p);
    final ids = setor?.assessoresPastaUsuarioIds ?? const <String>[];
    final s = _selecionado[n]?.trim();
    if (s != null && ids.contains(s)) return s;
    return null;
  }

  Widget _blocoPasta(PastaAssessoramentoRef p, ThemeData theme) {
    final n = p.numero;
    final setor = widget.setorDaPasta(p);
    final ids = setor?.assessoresPastaUsuarioIds ?? const <String>[];
    final def = _definirDepois[n] == true;

    return Semantics(
      label: 'Pasta $n',
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pasta $n · ${p.tituloParaExibicao(widget.setoresCatalogo)}',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                setor != null
                    ? 'Setor: ${setor.sigla} · ${setor.descricao}'
                    : 'Nenhum setor dedicado a esta pasta no cadastro.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 10),
              if (ids.isEmpty)
                Text(
                  'Não há assessores vinculados a esta pasta no cadastro de setores. '
                  'Marque «Definir depois» para salvar e atribuir depois nas configurações.',
                  style: TextStyle(fontSize: 12, color: Colors.orange.shade900),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: _valorDropdownValido(p),
                  decoration: const InputDecoration(
                    labelText: 'Assessor da pasta',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final uid in ids)
                      DropdownMenuItem(
                        value: uid,
                        child: Text(_nomeUsuario(uid).isEmpty
                            ? uid
                            : _nomeUsuario(uid)),
                      ),
                  ],
                  onChanged: def
                      ? null
                      : (v) {
                          setState(() => _selecionado[n] = v);
                        },
                ),
              const SizedBox(height: 8),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Definir assessor depois'),
                value: def,
                onChanged: ids.isEmpty
                    ? null
                    : (v) {
                        setState(() {
                          _definirDepois[n] = v == true;
                          if (v == true) {
                            _selecionado[n] = null;
                          }
                        });
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
