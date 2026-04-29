import 'package:flutter/material.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_alertas_visibilidade.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_models.dart';
import '../../domain/sis_liminar_perfil_operador.dart';
import '../sis_liminar_theme.dart';

class SisLiminarAlertasPage extends StatefulWidget {
  const SisLiminarAlertasPage({
    super.key,
    required this.repo,
    required this.onChanged,
    this.usuarioLogado,
    this.administradorVeTodasPastas = false,
    this.setoresMenu = const [],
    this.perfilOperador,
    this.pastasPermitidasOverride,
  });

  final LiminaresRepository repo;
  final VoidCallback onChanged;
  final UsuarioModel? usuarioLogado;
  final bool administradorVeTodasPastas;
  final List<LiminarSetor> setoresMenu;
  final SisLiminarPerfilOperador? perfilOperador;
  final Set<int>? pastasPermitidasOverride;

  @override
  State<SisLiminarAlertasPage> createState() => _SisLiminarAlertasPageState();
}

class _SisLiminarAlertasPageState extends State<SisLiminarAlertasPage> {
  /// `null` = todos; senão filtra por [PastaAssessoramento.tipoBadge].
  PastaAssessoramento? _filtroPasta;

  @override
  Widget build(BuildContext context) {
    final visiveis = <AlertaLiminar>[
      for (final a in widget.repo.alertas)
        if (alertaLiminarVisivelParaUsuario(
          a,
          widget.usuarioLogado?.id,
          verTodosOsAlertas: widget.administradorVeTodasPastas,
          setores: widget.setoresMenu,
          perfilOperador: widget.perfilOperador,
          pastasPermitidasOverride: widget.pastasPermitidasOverride,
          liminarPorId: widget.repo.getById,
        ))
          a,
    ];
    final filtrada = _filtroPasta == null
        ? visiveis
        : visiveis.where((a) => a.tipoBadge == _filtroPasta!.tipoBadge).toList();
    final nao = visiveis.where((a) => !a.lido).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Material(
        color: Colors.white,
        elevation: 1,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.notifications_active, color: nao > 0 ? Colors.red : Colors.grey),
                  const SizedBox(width: 8),
                  Text(
                    '$nao não lidos',
                    style: TextStyle(color: nao > 0 ? Colors.red : Colors.grey.shade700),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () async {
                      await widget.repo.marcarTodosAlertasLidos(
                        usuarioId: widget.usuarioLogado?.id,
                        administradorVeTodasPastas:
                            widget.administradorVeTodasPastas,
                        setores: widget.setoresMenu,
                        perfilOperador: widget.perfilOperador,
                        pastasPermitidasOverride: widget.pastasPermitidasOverride,
                      );
                      widget.onChanged();
                      if (mounted) setState(() {});
                    },
                    child: const Text('Marcar todos como lidos'),
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                children: [
                  const Expanded(
                    child: Text('Histórico de alertas', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  SizedBox(
                    width: 200,
                    child: DropdownButtonFormField<PastaAssessoramento?>(
                      initialValue: _filtroPasta,
                      decoration: const InputDecoration(
                        labelText: 'Pasta',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<PastaAssessoramento?>(
                          value: null,
                          child: Text('Todas'),
                        ),
                        for (final p in PastaAssessoramento.values)
                          DropdownMenuItem(
                            value: p,
                            child: Text(p.tipoBadge, overflow: TextOverflow.ellipsis),
                          ),
                      ],
                      onChanged: (v) => setState(() => _filtroPasta = v),
                    ),
                  ),
                ],
              ),
              const Divider(),
              ...filtrada.map(
                (a) => ListTile(
                  leading: Icon(
                    a.tipoBadge.startsWith('Pasta')
                        ? Icons.folder_special_outlined
                        : a.tipoBadge.contains('vencido')
                            ? Icons.warning_amber
                            : Icons.add_circle_outline,
                    color: a.tipoBadge.startsWith('Pasta')
                        ? Colors.indigo.shade700
                        : a.tipoBadge.contains('vencido')
                            ? Colors.red
                            : SisLiminarTheme.primaryBlue,
                  ),
                  title: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: a.tipoBadge.contains('vencido') ? Colors.red.shade50 : Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(a.tipoBadge, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      if (!a.lido) ...[
                        const SizedBox(width: 6),
                        Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.blue, shape: BoxShape.circle)),
                      ],
                    ],
                  ),
                  subtitle: Text('${a.mensagem}\n${a.criadoEm.toString().substring(0, 19)}'),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(onPressed: () {}, child: const Text('Ver')),
                      TextButton.icon(
                        onPressed: () async {
                          await widget.repo.marcarAlertaLido(a.id);
                          widget.onChanged();
                          if (mounted) setState(() {});
                        },
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Lido'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
