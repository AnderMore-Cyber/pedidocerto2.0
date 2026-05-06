import 'package:flutter/material.dart';

import '../../modules/sistema/repositories/sistema_mensagem_global_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';

/// Administradores: texto exibido em modal para todos os usuários (nova revisão = novo aviso).
class AdminMensagemGlobalScreen extends StatefulWidget {
  const AdminMensagemGlobalScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<AdminMensagemGlobalScreen> createState() =>
      _AdminMensagemGlobalScreenState();
}

class _AdminMensagemGlobalScreenState extends State<AdminMensagemGlobalScreen> {
  final _repo = SistemaMensagemGlobalRepository();
  final _titulo = TextEditingController();
  final _corpo = TextEditingController();
  bool _ativo = false;
  bool _carregando = true;
  bool _salvando = false;
  String? _erro;
  String? _ultimaAtualizacaoTxt;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _titulo.dispose();
    _corpo.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final row = await _repo.buscarAtual();
      if (!mounted) return;
      if (row == null) {
        setState(() {
          _carregando = false;
          _erro =
              'Registro não encontrado. Aplique a migration sistema_mensagem_global no Supabase.';
        });
        return;
      }
      _titulo.text = row.titulo?.trim() ?? '';
      _corpo.text = row.corpo;
      _ativo = row.ativo;
      _ultimaAtualizacaoTxt = _formatarData(row.updatedAt);
      setState(() => _carregando = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _carregando = false;
          _erro = e.toString();
        });
      }
    }
  }

  String _formatarData(DateTime d) {
    final l = d.toLocal();
    return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year} '
        '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _salvar() async {
    if (_ativo && _corpo.text.trim().isEmpty) {
      setState(() => _erro = 'Para ativar o aviso, preencha o texto da mensagem.');
      return;
    }
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      final salvo = await _repo.salvar(
        titulo: _titulo.text.trim().isEmpty ? null : _titulo.text.trim(),
        corpo: _corpo.text,
        ativo: _ativo,
      );
      if (!mounted) return;
      setState(() {
        _ultimaAtualizacaoTxt = _formatarData(salvo.updatedAt);
        _salvando = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mensagem publicada. Quem já dispensou uma versão anterior verá o aviso na próxima verificação.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _salvando = false;
          _erro = e.toString();
        });
      }
    }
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
        title: const Text('Mensagem global'),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : ConstrainedContent(
              maxWidth: 720,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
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
                      'Exibido no centro da tela para quem estiver usando o sistema e na primeira tela após abrir o app. '
                      'Cada nova publicação gera uma nova revisão (todos verão de novo até tocarem em «Entendi»).',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    if (_ultimaAtualizacaoTxt != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Última revisão no servidor: $_ultimaAtualizacaoTxt',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aviso ativo'),
                      subtitle: const Text(
                        'Desligue para ocultar o comunicado até você publicar de novo.',
                      ),
                      value: _ativo,
                      onChanged: _salvando
                          ? null
                          : (v) => setState(() => _ativo = v),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _titulo,
                      enabled: !_salvando,
                      decoration: const InputDecoration(
                        labelText: 'Título (opcional)',
                        border: OutlineInputBorder(),
                        hintText: 'Ex.: Atualização do sistema',
                      ),
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _corpo,
                      enabled: !_salvando,
                      decoration: const InputDecoration(
                        labelText: 'Mensagem',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                        hintText:
                            'Ex.: Publicamos uma nova versão. Na web, recarregue com Ctrl+F5 após o deploy.',
                      ),
                      minLines: 6,
                      maxLines: 14,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _salvando ? null : _salvar,
                      icon: _salvando
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.publish_outlined),
                      label: Text(_salvando ? 'Salvando…' : 'Publicar'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            vertical: 14, horizontal: 20),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
