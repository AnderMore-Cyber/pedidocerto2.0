import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../modules/usuarios/models/usuario_model.dart';
import '../modules/usuarios/services/perfil_foto_storage_service.dart';
import '../theme/pedido_certo_theme.dart';
import 'usuario_perfil_avatar.dart';

Map<int, List<UsuarioModel>> _porDiaNoMes(
  List<UsuarioModel> lista,
  int mes,
) {
  final map = <int, List<UsuarioModel>>{};
  for (final p in lista) {
    final n = p.nascimento;
    if (n == null || n.month != mes) continue;
    map.putIfAbsent(n.day, () => []).add(p);
  }
  for (final e in map.entries) {
    e.value.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
  }
  return map;
}

DateTime _amanhaDe(DateTime ref) =>
    DateTime(ref.year, ref.month, ref.day).add(const Duration(days: 1));

bool _ehAniversarioEm(UsuarioModel u, DateTime dia) {
  final n = u.nascimento;
  if (n == null) return false;
  return n.month == dia.month && n.day == dia.day;
}

/// Calendário do mês com aniversariantes; permite navegar entre meses.
class AniversariantesMesCalendarCard extends StatefulWidget {
  const AniversariantesMesCalendarCard({
    super.key,
    required this.carregarAniversariantes,
    this.usuarioLogado,
  });

  final Future<List<UsuarioModel>> Function(DateTime referencia)
      carregarAniversariantes;
  final UsuarioModel? usuarioLogado;

  @override
  State<AniversariantesMesCalendarCard> createState() =>
      AniversariantesMesCalendarCardState();
}

class AniversariantesMesCalendarCardState
    extends State<AniversariantesMesCalendarCard> {
  static final _foto = PerfilFotoStorageService();

  late DateTime _mesExibido;
  List<UsuarioModel> _aniversariantes = [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _mesExibido = DateTime(n.year, n.month, 1);
    WidgetsBinding.instance.addPostFrameCallback((_) => _recarregar());
  }

  @override
  void didUpdateWidget(covariant AniversariantesMesCalendarCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.usuarioLogado?.id != oldWidget.usuarioLogado?.id) {
      irParaMesCorrente();
    }
  }

  /// Recarrega a lista para o mês atualmente selecionado (ex.: pull-to-refresh).
  Future<void> recarregar() => _recarregar();

  /// Volta ao mês corrente e recarrega (ex.: troca de usuário logado).
  void irParaMesCorrente() {
    final n = DateTime.now();
    setState(() {
      _mesExibido = DateTime(n.year, n.month, 1);
    });
    _recarregar();
  }

  Future<void> _recarregar() async {
    if (!mounted) return;
    setState(() => _carregando = true);
    try {
      final list = await widget.carregarAniversariantes(_mesExibido);
      if (mounted) setState(() => _aniversariantes = list);
    } catch (_) {
      if (mounted) setState(() => _aniversariantes = []);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _mesAnterior() {
    setState(() {
      _mesExibido = DateTime(_mesExibido.year, _mesExibido.month - 1, 1);
    });
    _recarregar();
  }

  void _mesProximo() {
    setState(() {
      _mesExibido = DateTime(_mesExibido.year, _mesExibido.month + 1, 1);
    });
    _recarregar();
  }

  void _abrirDia(BuildContext context, int dia, List<UsuarioModel> pessoas) {
    final dataRef = DateTime(_mesExibido.year, _mesExibido.month, dia);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  DateFormat("d 'de' MMMM", 'pt_BR').format(dataRef),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.45,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: pessoas.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final p = pessoas[i];
                      final url = _foto.getPublicUrl(p.fotoPerfilPath);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: UsuarioPerfilAvatar(
                          nome: p.nome,
                          fotoPublicUrl: url.isEmpty ? null : url,
                          radius: 22,
                          backgroundColor:
                              const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                          initialsColor: const Color(0xFF5B21B6),
                        ),
                        title: Text(
                          p.nome,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: p.cargo != null && p.cargo!.trim().isNotEmpty
                            ? Text(p.cargo!.trim())
                            : null,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final y = _mesExibido.year;
    final m = _mesExibido.month;
    final tituloMesAno = () {
      final raw = DateFormat.yMMMM('pt_BR').format(DateTime(y, m, 1));
      return raw.isNotEmpty
          ? '${raw[0].toUpperCase()}${raw.substring(1)}'
          : raw;
    }();
    final porDia = _porDiaNoMes(_aniversariantes, m);
    final hoje = DateTime.now();
    final amanha = _amanhaDe(hoje);
    final logado = widget.usuarioLogado;
    final mesVisivelEhMesDeAmanha =
        amanha.year == y && amanha.month == m;
    final seuAnivAmanha = mesVisivelEhMesDeAmanha &&
        logado != null &&
        _ehAniversarioEm(logado, amanha);
    final outrosAmanha = mesVisivelEhMesDeAmanha
        ? _aniversariantes
            .where((u) => u.id != logado?.id && _ehAniversarioEm(u, amanha))
            .toList()
        : <UsuarioModel>[];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: PedidoCertoTheme.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8B5CF6).withValues(alpha: 0.07),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                        const Color(0xFF8B5CF6).withValues(alpha: 0.07),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.cake_outlined,
                    color: Color(0xFF6D28D9),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aniversariantes do mês',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Mês anterior',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            onPressed: _carregando ? null : _mesAnterior,
                            icon: Icon(
                              Icons.chevron_left,
                              color: _carregando
                                  ? theme.disabledColor
                                  : const Color(0xFF6D28D9),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              tituloMesAno,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: const Color(0xFF64748B),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Próximo mês',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            onPressed: _carregando ? null : _mesProximo,
                            icon: Icon(
                              Icons.chevron_right,
                              color: _carregando
                                  ? theme.disabledColor
                                  : const Color(0xFF6D28D9),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (seuAnivAmanha || outrosAmanha.isNotEmpty) ...[
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                  ),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.wb_sunny_outlined,
                          color: Color(0xFFB45309), size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Amanhã',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF92400E),
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (logado != null &&
                                _ehAniversarioEm(logado, amanha))
                              Row(
                                children: [
                                  UsuarioPerfilAvatar(
                                    nome: logado.nome,
                                    fotoPublicUrl: _foto
                                            .getPublicUrl(logado.fotoPerfilPath)
                                            .isEmpty
                                        ? null
                                        : _foto.getPublicUrl(logado.fotoPerfilPath),
                                    radius: 16,
                                    backgroundColor: const Color(0xFF8B5CF6)
                                        .withValues(alpha: 0.14),
                                    initialsColor: const Color(0xFF5B21B6),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'É o seu aniversário, ${logado.nome.split(' ').first}!',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                        color: const Color(0xFF78350F),
                                        height: 1.35,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            if (outrosAmanha.isNotEmpty) ...[
                              if (seuAnivAmanha) const SizedBox(height: 8),
                              Text(
                                outrosAmanha.length == 1
                                    ? 'Também: ${outrosAmanha.first.nome}'
                                    : 'Também: ${outrosAmanha.length} colaboradores',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: const Color(0xFF78350F),
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (_carregando)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                ),
              )
            else if (_aniversariantes.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4, top: 4),
                child: Text(
                  'Nenhum colaborador com data de nascimento neste mês. '
                  'Datas são preenchidas em «Meus dados» / cadastro de usuários.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF64748B),
                    height: 1.45,
                  ),
                ),
              )
            else ...[
              _MonthCalendarGrid(
                year: y,
                month: m,
                hoje: hoje,
                porDia: porDia,
                onCelulaComPessoas: (dia, pessoas) =>
                    _abrirDia(context, dia, pessoas),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MonthCalendarGrid extends StatelessWidget {
  const _MonthCalendarGrid({
    required this.year,
    required this.month,
    required this.hoje,
    required this.porDia,
    required this.onCelulaComPessoas,
  });

  final int year;
  final int month;
  final DateTime hoje;
  final Map<int, List<UsuarioModel>> porDia;
  final void Function(int dia, List<UsuarioModel> pessoas) onCelulaComPessoas;

  static final _foto = PerfilFotoStorageService();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final offset = first.weekday - 1;
    final totalCells = offset + daysInMonth;
    final rows = (totalCells / 7).ceil();

    const labels = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

    return Column(
      children: [
        Row(
          children: [
            for (final l in labels)
              Expanded(
                child: Center(
                  child: Text(
                    l,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++) ...[
          SizedBox(
            height: 56,
            child: Row(
              children: [
                for (var c = 0; c < 7; c++) ...[
                  Expanded(
                    child: _buildCell(
                      context,
                      index: r * 7 + c,
                      offset: offset,
                      daysInMonth: daysInMonth,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (r < rows - 1) const SizedBox(height: 4),
        ],
      ],
    );
  }

  Widget _buildCell(
    BuildContext context, {
    required int index,
    required int offset,
    required int daysInMonth,
  }) {
    final theme = Theme.of(context);
    final dayNum = index - offset + 1;
    if (dayNum < 1 || dayNum > daysInMonth) {
      return const SizedBox.shrink();
    }
    final cellDate = DateTime(year, month, dayNum);
    final ehHoje = cellDate.year == hoje.year &&
        cellDate.month == hoje.month &&
        cellDate.day == hoje.day;
    final amanha = DateTime(hoje.year, hoje.month, hoje.day)
        .add(const Duration(days: 1));
    final ehAmanha = cellDate.year == amanha.year &&
        cellDate.month == amanha.month &&
        cellDate.day == amanha.day;
    final lista = porDia[dayNum];
    final n = lista?.length ?? 0;

    final borderColor = ehHoje
        ? PedidoCertoTheme.brandNavy
        : ehAmanha
            ? const Color(0xFFF59E0B)
            : const Color(0xFFE2E8F0);

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: ehHoje
            ? PedidoCertoTheme.brandNavy.withValues(alpha: 0.06)
            : ehAmanha
                ? const Color(0xFFFEF3C7).withValues(alpha: 0.5)
                : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: n > 0 ? () => onCelulaComPessoas(dayNum, lista!) : null,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: borderColor.withValues(alpha: ehHoje || ehAmanha ? 0.55 : 0.9),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
            child: Column(
              children: [
                Text(
                  '$dayNum',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: ehHoje
                        ? PedidoCertoTheme.brandNavy
                        : const Color(0xFF475569),
                    fontSize: 11,
                  ),
                ),
                const Spacer(),
                if (n == 1)
                  UsuarioPerfilAvatar(
                    nome: lista!.first.nome,
                    fotoPublicUrl: () {
                      final u = _foto.getPublicUrl(lista.first.fotoPerfilPath);
                      return u.isEmpty ? null : u;
                    }(),
                    radius: 12,
                    backgroundColor:
                        const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                    initialsColor: const Color(0xFF5B21B6),
                  )
                else if (n > 1)
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      UsuarioPerfilAvatar(
                        nome: lista!.first.nome,
                        fotoPublicUrl: () {
                          final u =
                              _foto.getPublicUrl(lista.first.fotoPerfilPath);
                          return u.isEmpty ? null : u;
                        }(),
                        radius: 12,
                        backgroundColor:
                            const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                        initialsColor: const Color(0xFF5B21B6),
                      ),
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6D28D9),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: PedidoCertoTheme.white, width: 1),
                          ),
                          child: Text(
                            '$n',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
