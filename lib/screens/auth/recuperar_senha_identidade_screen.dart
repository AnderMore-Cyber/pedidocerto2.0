import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../modules/usuarios/repositories/usuario_repository.dart';
import 'auth_errors.dart';
import 'auth_layout.dart';
import 'auth_styles.dart';

/// Redefine a senha após conferência de dados do cadastro (sem envio de e-mail).
/// Campos exibidos dependem do que está cadastrado para o e-mail informado.
class RecuperarSenhaIdentidadeScreen extends StatefulWidget {
  const RecuperarSenhaIdentidadeScreen({
    super.key,
    required this.onVoltar,
    this.onLoginSuccess,
  });

  final VoidCallback onVoltar;

  /// Após alterar a senha e entrar com sucesso (mesmo fluxo do login).
  final VoidCallback? onLoginSuccess;

  @override
  State<RecuperarSenhaIdentidadeScreen> createState() =>
      _RecuperarSenhaIdentidadeScreenState();
}

class _RecuperarSenhaIdentidadeScreenState
    extends State<RecuperarSenhaIdentidadeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _matriculaController = TextEditingController();
  final _nomeController = TextEditingController();
  final _finalCpfController = TextEditingController();
  final _finalContatoController = TextEditingController();
  final _senhaController = TextEditingController();
  final _confirmarSenhaController = TextEditingController();

  DateTime? _nascimento;
  bool _obscureSenhas = true;
  bool _loading = false;
  bool _buscandoCadastro = false;
  String? _erro;
  String? _msgBusca;

  /// E-mail da última busca bem-sucedida (limpa o formulário dinâmico se mudar).
  String? _emailChave;

  bool _cadastroEncontrado = false;
  bool _requerMatricula = false;
  bool _requerCpf = false;
  bool _requerContato = false;
  bool _requerNascimento = false;

  static final _fmtData = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_aoMudarEmail);
  }

  void _aoMudarEmail() {
    final e = _emailController.text.trim().toLowerCase();
    if (_emailChave != null && e != _emailChave) {
      _limparPerfilCarregado();
    }
  }

  void _limparPerfilCarregado() {
    setState(() {
      _emailChave = null;
      _cadastroEncontrado = false;
      _requerMatricula = false;
      _requerCpf = false;
      _requerContato = false;
      _requerNascimento = false;
      _msgBusca = null;
      _matriculaController.clear();
      _nomeController.clear();
      _finalCpfController.clear();
      _finalContatoController.clear();
      _senhaController.clear();
      _confirmarSenhaController.clear();
      _nascimento = null;
    });
  }

  @override
  void dispose() {
    _emailController.removeListener(_aoMudarEmail);
    _emailController.dispose();
    _matriculaController.dispose();
    _nomeController.dispose();
    _finalCpfController.dispose();
    _finalContatoController.dispose();
    _senhaController.dispose();
    _confirmarSenhaController.dispose();
    super.dispose();
  }

  String? _nascimentoIso() {
    final d = _nascimento;
    if (d == null) return null;
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  Future<void> _escolherData() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _nascimento ?? DateTime(now.year - 30),
      firstDate: DateTime(1900),
      lastDate: now,
      locale: Localizations.localeOf(context),
    );
    if (picked != null) setState(() => _nascimento = picked);
  }

  Future<void> _buscarCadastro() async {
    if (!mounted) return;
    setState(() {
      _msgBusca = null;
      _erro = null;
    });

    final email = _emailController.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _msgBusca = 'Informe um e-mail válido.');
      return;
    }

    setState(() => _buscandoCadastro = true);
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'password-reset-campos',
        body: {'email': email},
      );

      final data = res.data;
      if (res.status != 200) {
        String msg = 'Não foi possível consultar o cadastro. Tente novamente.';
        if (data is Map && data['error'] != null) {
          msg = data['error'].toString();
        }
        if (mounted) {
          setState(() {
            _msgBusca = msg;
            _cadastroEncontrado = false;
            _emailChave = null;
          });
        }
        return;
      }

      if (data is! Map) {
        if (mounted) {
          setState(() {
            _msgBusca = 'Resposta inválida do servidor.';
            _cadastroEncontrado = false;
            _emailChave = null;
          });
        }
        return;
      }

      if (data['encontrado'] != true) {
        if (mounted) {
          setState(() {
            _cadastroEncontrado = false;
            _emailChave = null;
            _msgBusca = 'Não encontramos cadastro com este e-mail.';
          });
        }
        return;
      }

      if (data['pendente_aprovacao'] == true) {
        if (mounted) {
          setState(() {
            _cadastroEncontrado = false;
            _emailChave = null;
            _msgBusca =
                'Sua conta ainda aguarda aprovação. Não é possível redefinir a senha por aqui; entre em contato com o administrador.';
          });
        }
        return;
      }

      if (data['acesso_desativado'] == true) {
        if (mounted) {
          setState(() {
            _cadastroEncontrado = false;
            _emailChave = null;
            _msgBusca = mensagemAcessoDesativado;
          });
        }
        return;
      }

      if (mounted) {
        setState(() {
          _cadastroEncontrado = true;
          _emailChave = email;
          _msgBusca = null;
          _requerMatricula = data['requer_matricula'] == true;
          _requerCpf = data['requer_cpf'] == true;
          _requerContato = data['requer_contato'] == true;
          _requerNascimento = data['requer_nascimento'] == true;
          _matriculaController.clear();
          _nomeController.clear();
          _finalCpfController.clear();
          _finalContatoController.clear();
          _senhaController.clear();
          _confirmarSenhaController.clear();
          _nascimento = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _msgBusca = e.toString();
          _cadastroEncontrado = false;
          _emailChave = null;
        });
      }
    } finally {
      if (mounted) setState(() => _buscandoCadastro = false);
    }
  }

  Future<void> _enviar() async {
    if (!mounted) return;
    setState(() => _erro = null);

    if (!_cadastroEncontrado || _emailChave == null) {
      setState(() => _erro = 'Primeiro busque o cadastro pelo e-mail.');
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    if (_requerNascimento && _nascimento == null) {
      setState(() => _erro = 'Informe a data de nascimento.');
      return;
    }

    setState(() => _loading = true);
    final email = _emailController.text.trim().toLowerCase();
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'password-reset-por-identidade',
        body: {
          'email': email,
          'matricula': _requerMatricula ? _matriculaController.text.trim() : '',
          'nome': _nomeController.text.trim(),
          'final_cpf': _requerCpf ? _finalCpfController.text.trim() : '',
          'final_contato':
              _requerContato ? _finalContatoController.text.trim() : '',
          'nascimento':
              _requerNascimento ? (_nascimentoIso() ?? '') : '',
          'nova_senha': _senhaController.text,
        },
      );

      if (res.status != 200) {
        String msg = 'Não foi possível concluir. Tente novamente.';
        final data = res.data;
        if (data is Map && data['error'] != null) {
          msg = data['error'].toString();
        }
        if (mounted) {
          setState(() {
            _erro = msg;
            _loading = false;
          });
        }
        return;
      }

      await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: _senhaController.text,
      );

      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid != null) {
        try {
          final usuario = await UsuarioRepository().getUsuarioById(uid);
          if (usuario != null && usuario.isPendenteAprovacao) {
            await Supabase.instance.client.auth.signOut();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text(mensagemCadastroAguardaAdministrador)),
              );
              setState(() => _loading = false);
              widget.onVoltar();
            }
            return;
          }
        } catch (_) {}
      }

      if (mounted) {
        setState(() => _loading = false);
        widget.onLoginSuccess?.call();
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _erro = mensagemErroAuthAmigavel(e.message);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mostrarFormulario = _cadastroEncontrado && _emailChave != null;

    return AuthLayout(
      cardWidth: 480,
      cardMaxWidth: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AuthCardHeader(),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Redefinir senha',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Informe o e-mail do cadastro para carregar quais dados '
                    'precisam ser confirmados. Não enviamos link por e-mail.',
                    style: TextStyle(color: Color(0xFF6B7280), fontSize: 14),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: authInputDecoration(
                      labelText: 'E-mail cadastrado',
                      hintText: 'seu@email.com',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Informe o e-mail';
                      }
                      if (!v.contains('@')) return 'E-mail inválido';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      onPressed: (_loading || _buscandoCadastro)
                          ? null
                          : _buscarCadastro,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF111827),
                        side: const BorderSide(color: Color(0xFFE0E0E0)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _buscandoCadastro
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'BUSCAR CADASTRO',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5,
                              ),
                            ),
                    ),
                  ),
                  if (_msgBusca != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _msgBusca!,
                      style: TextStyle(
                        color: Colors.red.shade800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  if (mostrarFormulario) ...[
                    const SizedBox(height: 20),
                    Text(
                      _textoResumoCampos(),
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_requerMatricula) ...[
                      TextFormField(
                        controller: _matriculaController,
                        decoration: authInputDecoration(
                          labelText: 'Matrícula',
                        ),
                        validator: (v) {
                          if (!_requerMatricula) return null;
                          if (v == null || v.trim().isEmpty) {
                            return 'Informe a matrícula';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _nomeController,
                      textCapitalization: TextCapitalization.words,
                      decoration: authInputDecoration(
                        labelText: 'Nome completo',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Informe o nome';
                        }
                        return null;
                      },
                    ),
                    if (_requerCpf) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _finalCpfController,
                        keyboardType: TextInputType.number,
                        decoration: authInputDecoration(
                          labelText: '4 últimos dígitos do CPF',
                          hintText: 'Ex.: se o CPF termina em …-1234, digite 1234',
                        ),
                        validator: (v) {
                          if (!_requerCpf) return null;
                          if (v == null || onlyDigits(v).length != 4) {
                            return 'Informe exatamente os 4 últimos dígitos do CPF';
                          }
                          return null;
                        },
                      ),
                    ],
                    if (_requerContato) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _finalContatoController,
                        keyboardType: TextInputType.phone,
                        decoration: authInputDecoration(
                          labelText: '4 últimos dígitos do telefone / contato',
                          hintText: 'Somente os 4 últimos dígitos do número cadastrado',
                        ),
                        validator: (v) {
                          if (!_requerContato) return null;
                                                   if (v == null || onlyDigits(v).length != 4) {
                            return 'Informe exatamente os 4 últimos dígitos';
                          }
                          return null;
                        },
                      ),
                    ],
                    if (_requerNascimento) ...[
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _escolherData,
                        borderRadius: BorderRadius.circular(8),
                        child: InputDecorator(
                          decoration: authInputDecoration(
                            labelText: 'Data de nascimento',
                            hintText: 'Toque para escolher',
                          ),
                          child: Text(
                            _nascimento != null
                                ? _fmtData.format(_nascimento!)
                                : '',
                            style: TextStyle(
                              fontSize: 16,
                              color: _nascimento != null
                                  ? const Color(0xFF111827)
                                  : Colors.grey.shade400,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _senhaController,
                      obscureText: _obscureSenhas,
                      decoration: authInputDecoration(
                        labelText: 'Nova senha',
                        hintText: '••••••••',
                        suffixIcon: IconButton(
                          tooltip: _obscureSenhas
                              ? 'Mostrar senhas'
                              : 'Ocultar senhas',
                          onPressed: () => setState(
                              () => _obscureSenhas = !_obscureSenhas),
                          icon: Icon(
                            _obscureSenhas
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: const Color(0xFF6B7280),
                          ),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) {
                          return 'Informe a nova senha';
                        }
                        if (v.length < 6) return 'Mínimo 6 caracteres';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _confirmarSenhaController,
                      obscureText: _obscureSenhas,
                      decoration: authInputDecoration(
                        labelText: 'Confirmar nova senha',
                        hintText: '••••••••',
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) {
                          return 'Confirme a nova senha';
                        }
                        if (v != _senhaController.text) {
                          return 'As senhas não coincidem';
                        }
                        return null;
                      },
                    ),
                  ],
                  if (_erro != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _erro!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ],
                  if (mostrarFormulario) ...[
                    const SizedBox(height: 20),
                    authPrimaryButton(
                      onPressed: _enviar,
                      label: 'CONFIRMAR E REDEFINIR SENHA',
                      loading: _loading,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Center(
                    child: authTextLink(
                      text: 'Voltar ao login',
                      onTap: (_loading || _buscandoCadastro)
                          ? () {}
                          : widget.onVoltar,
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

  String _textoResumoCampos() {
    final partes = <String>['nome completo', 'nova senha'];
    if (_requerMatricula) partes.insert(0, 'matrícula');
    if (_requerCpf) partes.add('4 últimos dígitos do CPF');
    if (_requerContato) partes.add('4 últimos dígitos do telefone');
    if (_requerNascimento) partes.add('data de nascimento');
    return 'Para este e-mail, confira: ${partes.join(', ')}.';
  }

  /// Mantém só dígitos para validação de tamanho mínimo.
  String onlyDigits(String s) => s.replaceAll(RegExp(r'\D'), '');
}
