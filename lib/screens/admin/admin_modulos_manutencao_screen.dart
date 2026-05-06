import 'package:flutter/material.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/sistema/models/portal_modulo_manutencao_model.dart';
import '../../modules/sistema/repositories/portal_modulo_manutencao_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';
import '../portal/portal_institucional_dashboard.dart';

/// Administradores globais: indisponibilizar módulos do portal (demais usuários veem aviso de manutenção).
class AdminModulosManutencaoScreen extends StatefulWidget {
  const AdminModulosManutencaoScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<AdminModulosManutencaoScreen> createState() =>
      _AdminModulosManutencaoScreenState();
}

class _AdminModulosManutencaoScreenState extends State<AdminModulosManutencaoScreen> {
  final _repo = PortalModuloManutencaoRepository();
  bool _carregando = true;
  String? _erro;
  Map<String, PortalModuloManutencaoModel> _mapa = {};
  final Map<String, bool> _salvando = {};

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final m = await _repo.mapa();
      if (mounted) {
        setState(() {
          _mapa = m;
          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  PortalModuloManutencaoModel _efetivo(String moduloId) {
    return _mapa[moduloId] ??
        PortalModuloManutencaoModel(
          moduloId: moduloId,
          indisponivel: false,
          previsaoOnlineEm: null,
          mensagemOpcional: null,
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
  }

  Future<void> _salvarModulo(
    String moduloId,
    bool indisponivel,
    DateTime? previsao,
    String mensagem,
  ) async {
    setState(() => _salvando[moduloId] = true);
    try {
      final m = PortalModuloManutencaoModel(
        moduloId: moduloId,
        indisponivel: indisponivel,
        previsaoOnlineEm: indisponivel ? previsao : null,
        mensagemOpcional: indisponivel && mensagem.trim().isNotEmpty
            ? mensagem.trim()
            : null,
        updatedAt: DateTime.now().toUtc(),
      );
      final salvo = await _repo.salvar(m);
      if (!mounted) return;
      setState(() {
        _mapa[moduloId] = salvo;
        _salvando[moduloId] = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '«${ModuloSistema.titulo(moduloId)}» atualizado.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _salvando[moduloId] = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _pickPrevisao(
    BuildContext context,
    DateTime? atual,
    void Function(DateTime?) onEscolhido,
  ) async {
    final base = atual ?? DateTime.now().add(const Duration(hours: 2));
    final d = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (d == null || !context.mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
    );
    if (t == null || !context.mounted) return;
    onEscolhido(DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE8EEF4),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
          tooltip: 'Voltar',
        ),
        title: const Text('Módulos em manutenção'),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: _carregando ? null : _carregar,
            icon: const Icon(Icons.refresh_outlined),
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : ConstrainedContent(
              maxWidth: 720,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_erro != null) ...[
                      Material(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(_erro!,
                              style: const TextStyle(
                                  color: Colors.red, fontSize: 13)),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Text(
                      'Marque um módulo como indisponível durante ajustes. '
                      'Usuários que não são administradores globais verão aviso de manutenção no portal e não poderão entrar. '
                      'Administradores globais continuam com acesso.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    const SizedBox(height: 20),
                    for (final id in ModuloSistema.modulosCardInicioPortal) ...[
                      _ModuloManutencaoCard(
                        moduloId: id,
                        inicial: _efetivo(id),
                        salvando: _salvando[id] == true,
                        onSalvar: _salvarModulo,
                        onPickPrevisao: _pickPrevisao,
                      ),
                      const SizedBox(height: 14),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

class _ModuloManutencaoCard extends StatefulWidget {
  const _ModuloManutencaoCard({
    required this.moduloId,
    required this.inicial,
    required this.salvando,
    required this.onSalvar,
    required this.onPickPrevisao,
  });

  final String moduloId;
  final PortalModuloManutencaoModel inicial;
  final bool salvando;
  final Future<void> Function(
    String moduloId,
    bool indisponivel,
    DateTime? previsao,
    String mensagem,
  ) onSalvar;
  final Future<void> Function(
    BuildContext context,
    DateTime? atual,
    void Function(DateTime?) onEscolhido,
  ) onPickPrevisao;

  @override
  State<_ModuloManutencaoCard> createState() => _ModuloManutencaoCardState();
}

class _ModuloManutencaoCardState extends State<_ModuloManutencaoCard> {
  late bool _indisponivel;
  late DateTime? _previsao;
  late final TextEditingController _msg = TextEditingController();

  @override
  void initState() {
    super.initState();
    _applyInicial(widget.inicial);
  }

  @override
  void didUpdateWidget(covariant _ModuloManutencaoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.inicial.updatedAt != widget.inicial.updatedAt &&
        oldWidget.moduloId == widget.moduloId) {
      setState(() => _applyInicial(widget.inicial));
    }
  }

  void _applyInicial(PortalModuloManutencaoModel m) {
    _indisponivel = m.indisponivel;
    _previsao = m.previsaoOnlineEm;
    _msg.text = m.mensagemOpcional ?? '';
  }

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tituloPainel = portalTituloModuloPainel(widget.moduloId);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(ModuloSistema.icone(widget.moduloId),
                    color: PedidoCertoTheme.brandNavy),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tituloPainel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Indisponível (manutenção)'),
              subtitle: const Text(
                'Bloqueia acesso no portal, exceto administrador global.',
              ),
              value: _indisponivel,
              onChanged: widget.salvando
                  ? null
                  : (v) => setState(() => _indisponivel = v),
            ),
            if (_indisponivel) ...[
              OutlinedButton.icon(
                onPressed: widget.salvando
                    ? null
                    : () => widget.onPickPrevisao(context, _previsao, (dt) {
                          setState(() => _previsao = dt);
                        }),
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text(
                  _previsao == null
                      ? 'Definir previsão de volta ao ar'
                      : 'Previsão: ${_previsao!.day.toString().padLeft(2, '0')}/${_previsao!.month.toString().padLeft(2, '0')}/${_previsao!.year} '
                          '${_previsao!.hour.toString().padLeft(2, '0')}:${_previsao!.minute.toString().padLeft(2, '0')}',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _msg,
                enabled: !widget.salvando,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Mensagem opcional (ex.: ajuste de banco de dados)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: widget.salvando
                  ? null
                  : () => widget.onSalvar(
                        widget.moduloId,
                        _indisponivel,
                        _previsao,
                        _msg.text,
                      ),
              child: widget.salvando
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Salvar este módulo'),
            ),
          ],
        ),
      ),
    );
  }
}
