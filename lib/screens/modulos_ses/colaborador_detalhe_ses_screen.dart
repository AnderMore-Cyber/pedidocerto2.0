import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/audit/repositories/audit_log_repository.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../modules/usuarios/utils/usuario_carreira_timeline.dart';
import '../../theme/pedido_certo_theme.dart';
import '../profile/atualizar_dados_screen.dart';

/// Ficha do colaborador (modelo SES-MT).
class ColaboradorDetalheSesScreen extends StatefulWidget {
  const ColaboradorDetalheSesScreen({
    super.key,
    required this.usuario,
    required this.onVoltar,
    required this.onLogout,
    this.viewer,
  });

  final UsuarioModel usuario;
  final VoidCallback onVoltar;
  final VoidCallback onLogout;
  final UsuarioModel? viewer;

  @override
  State<ColaboradorDetalheSesScreen> createState() =>
      _ColaboradorDetalheSesScreenState();
}

class _ColaboradorDetalheSesScreenState extends State<ColaboradorDetalheSesScreen> {
  static const _label = Color(0xFF6B7280);
  static const _value = Color(0xFF111827);

  late UsuarioModel _usuario;
  List<EventoCarreira> _eventosCarreira = [];
  bool _carregandoTimeline = true;

  @override
  void initState() {
    super.initState();
    _usuario = widget.usuario;
    _carregarTimeline();
  }

  Future<void> _carregarTimeline() async {
    final id = _usuario.id;
    if (id == null) {
      if (mounted) setState(() => _carregandoTimeline = false);
      return;
    }
    setState(() => _carregandoTimeline = true);
    try {
      final logs = await AuditLogRepository()
          .getLogsForEntity(entityName: 'usuarios', entityId: id);
      final eventos = extrairEventosCarreira(logs);
      if (mounted) {
        setState(() {
          _eventosCarreira = eventos;
          _carregandoTimeline = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _eventosCarreira = [];
          _carregandoTimeline = false;
        });
      }
    }
  }

  Future<void> _recarregarUsuarioDepoisEdicao() async {
    final id = _usuario.id;
    if (id == null) return;
    final u = await UsuarioRepository().getUsuarioById(id);
    if (mounted && u != null) {
      setState(() => _usuario = u);
    }
    await _carregarTimeline();
  }

  bool get _podeEditar => widget.viewer?.isAdministrador ?? false;

  String _statusLabel() {
    if (_usuario.isPendenteAprovacao) return 'Pendente de aprovação';
    final s = _usuario.situacao?.trim();
    if (s == null || s.isEmpty) return 'Ativo';
    return s;
  }

  Color _statusColor() {
    final s = _statusLabel().toLowerCase();
    if (s.contains('pendente')) return const Color(0xFFF59E0B);
    if (s.contains('férias') || s.contains('ferias')) return const Color(0xFF6366F1);
    if (s.contains('afast')) return const Color(0xFFF97316);
    if (s.contains('inativ')) return const Color(0xFF9CA3AF);
    return const Color(0xFF22C55E);
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yyyy');
    final inicial =
        _usuario.nome.isNotEmpty ? _usuario.nome.trim()[0].toUpperCase() : '?';

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onVoltar,
        ),
        title: const Text('Detalhes do Colaborador'),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        elevation: 0,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _card(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundColor: PedidoCertoTheme.primaryBlue,
                        child: Text(
                          inicial,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _usuario.nome,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: _value,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _usuario.cargo ?? '—',
                              style: const TextStyle(
                                fontSize: 14,
                                color: _label,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: _statusColor().withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _statusLabel(),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _statusColor(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _secaoTitulo('Informações de Contato'),
                _card(
                  child: _gridInfo(context, [
                    _InfoItem(
                      Icons.email_outlined,
                      'E-mail',
                      _usuario.email ?? '—',
                    ),
                    _InfoItem(
                      Icons.phone_outlined,
                      'Contato',
                      _usuario.contato ?? '—',
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                _secaoTitulo('Informações de Emprego'),
                _card(
                  child: _gridInfo(context, [
                    _InfoItem(
                      Icons.work_outline,
                      'Cargo',
                      _usuario.cargo ?? '—',
                    ),
                    _InfoItem(
                      Icons.business_outlined,
                      'Departamento',
                      _departamento(),
                    ),
                    _InfoItem(
                      Icons.calendar_today_outlined,
                      'Data de Admissão',
                      _usuario.dataPosse != null
                          ? fmt.format(_usuario.dataPosse!)
                          : '—',
                    ),
                    _InfoItem(
                      Icons.schedule_outlined,
                      'Carga Horária',
                      _usuario.cargaHoraria ?? '—',
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                _secaoTitulo('Informações de Contrato'),
                _card(
                  child: _gridInfo(context, [
                    _InfoItem(
                      Icons.description_outlined,
                      'Regime/Contrato',
                      _usuario.regimeContrato ?? '—',
                    ),
                    _InfoItem(
                      Icons.event_outlined,
                      'Vencimento do Contrato',
                      _usuario.dataVencimentoContrato != null
                          ? fmt.format(_usuario.dataVencimentoContrato!)
                          : '—',
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                _secaoTitulo('Linha do tempo — cargo, departamento e regime'),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Histórico das alterações salvas no cadastro deste colaborador.',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                ),
                _linhaTempoCarreira(),
                const SizedBox(height: 14),
                _secaoTitulo('Formação'),
                _card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _linhaFormacao(
                        Icons.school_outlined,
                        'Escolaridade',
                        _usuario.escolaridade ?? '—',
                      ),
                      const SizedBox(height: 14),
                      _linhaFormacao(
                        Icons.menu_book_outlined,
                        'Formação — Nível / Titulação',
                        _nivelFormacao(),
                      ),
                      const SizedBox(height: 14),
                      _linhaFormacao(
                        Icons.category_outlined,
                        'Formação — Área de conhecimento',
                        _areaFormacao(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: widget.onVoltar,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: BorderSide(color: Colors.grey.shade400),
                        ),
                        child: const Text('Voltar'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _podeEditar && _usuario.id != null
                            ? () async {
                                await Navigator.of(context).push<void>(
                                  MaterialPageRoute<void>(
                                    builder: (ctx) => AtualizarDadosScreen(
                                      podeAcessarPainel: true,
                                      editingUserId: _usuario.id,
                                      onIrParaPainel: () =>
                                          Navigator.of(ctx).pop(),
                                      onSair: widget.onLogout,
                                    ),
                                  ),
                                );
                                await _recarregarUsuarioDepoisEdicao();
                              }
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: PedidoCertoTheme.primaryBlue,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Editar informações'),
                      ),
                    ),
                  ],
                ),
                if (!_podeEditar) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Apenas administradores podem editar o cadastro de outro usuário.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _departamento() {
    final s = _usuario.setorLotacao?.trim();
    if (s != null && s.isNotEmpty) return s;
    final u = _usuario.unidadeLotacao?.trim();
    if (u != null && u.isNotEmpty) return u;
    return '—';
  }

  /// Formação composta às vezes vem em um único campo; simplificação.
  String _nivelFormacao() {
    final f = _usuario.formacao ?? '';
    if (f.isEmpty) return '—';
    if (f.contains('—') || f.contains('-')) {
      final parts = f.split(RegExp(r'[—\-]'));
      return parts.isNotEmpty ? parts.first.trim() : f;
    }
    return f;
  }

  String _areaFormacao() {
    final f = _usuario.formacao ?? '';
    if (f.isEmpty) return '—';
    final parts = f.split(RegExp(r'[—\-]'));
    if (parts.length > 1) return parts.sublist(1).join(' — ').trim();
    return '—';
  }

  Widget _linhaTempoCarreira() {
    final dataFmt = DateFormat("dd/MM/yyyy 'às' HH:mm");
    if (_carregandoTimeline) {
      return _card(
        child: Row(
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: PedidoCertoTheme.primaryBlue,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Carregando histórico…',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }
    if (_eventosCarreira.isEmpty) {
      return _card(
        child: Text(
          'Nenhuma alteração de cargo, departamento ou regime/contrato registrada '
          'até o momento. Os eventos passam a aparecer após edições salvas no cadastro.',
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey.shade600,
            height: 1.45,
          ),
        ),
      );
    }
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _eventosCarreira.length; i++)
            _timelineEvento(
              _eventosCarreira[i],
              dataFmt,
              isLast: i == _eventosCarreira.length - 1,
            ),
        ],
      ),
    );
  }

  Widget _timelineEvento(
    EventoCarreira e,
    DateFormat dataFmt, {
    required bool isLast,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: PedidoCertoTheme.primaryBlue,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.35),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: const Color(0xFFE5E7EB),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dataFmt.format(e.data),
                    style: const TextStyle(fontSize: 12, color: _label),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    e.tipo,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _value,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (e.de != null && e.de!.isNotEmpty) ...[
                    Text.rich(
                      TextSpan(
                        style: const TextStyle(fontSize: 13, color: _label),
                        children: [
                          const TextSpan(
                            text: 'De: ',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          TextSpan(text: e.de),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text.rich(
                    TextSpan(
                      style: const TextStyle(fontSize: 13, color: _value),
                      children: [
                        const TextSpan(
                          text: 'Para: ',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _label,
                          ),
                        ),
                        TextSpan(
                          text: e.para,
                          style: const TextStyle(fontWeight: FontWeight.w600),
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
    );
  }

  Widget _secaoTitulo(String t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        t,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: _value,
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _gridInfo(BuildContext context, List<_InfoItem> itens) {
    return LayoutBuilder(
      builder: (context, c) {
        final two = c.maxWidth > 480;
        if (!two) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < itens.length; i++) ...[
                if (i > 0) const SizedBox(height: 16),
                _celula(itens[i]),
              ],
            ],
          );
        }
        return Wrap(
          spacing: 24,
          runSpacing: 16,
          children: itens.map((e) {
            return SizedBox(
              width: (c.maxWidth - 24) / 2,
              child: _celula(e),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _celula(_InfoItem e) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(e.icon, size: 20, color: _label),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                e.label,
                style: const TextStyle(
                  fontSize: 12,
                  color: _label,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                e.value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _value,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _linhaFormacao(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: _label),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: _label),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _value,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoItem {
  const _InfoItem(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;
}
