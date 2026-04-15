import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import 'auth_errors.dart';
import 'auth_layout.dart';
import 'auth_styles.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    this.onNavigateToLogin,

    /// Após cadastro concluído: login + aviso verde. [cadastroGerouSessao] liga tela preta até o signOut.
    this.onCadastroEnviadoIrParaLogin,
    this.onPosCadastroEncerrouSessao,

    /// Sessão encerrada após falha (ex.: duplicidade em `usuarios`): login com mensagem.
    this.onCadastroFalhouMostrarLogin,
  });

  final VoidCallback? onNavigateToLogin;
  final void Function(bool cadastroGerouSessao)? onCadastroEnviadoIrParaLogin;
  final VoidCallback? onPosCadastroEncerrouSessao;
  final void Function(String mensagem)? onCadastroFalhouMostrarLogin;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  final _matriculaController = TextEditingController();
  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();
  final _confirmarSenhaController = TextEditingController();
  bool _loading = false;
  String? _erro;
  Timer? _debounceMatricula;
  bool _verificandoMatricula = false;
  String? _matriculaErroInline;

  bool get _matriculaBloqueiaEnvio {
    final t = _matriculaController.text.trim();
    if (t.isEmpty) return false;
    return _verificandoMatricula || _matriculaErroInline != null;
  }

  @override
  void dispose() {
    _debounceMatricula?.cancel();
    _nomeController.dispose();
    _matriculaController.dispose();
    _emailController.dispose();
    _senhaController.dispose();
    _confirmarSenhaController.dispose();
    super.dispose();
  }

  void _agendarVerificacaoMatricula(String raw) {
    _debounceMatricula?.cancel();
    final t = raw.trim();
    if (t.isEmpty) {
      setState(() {
        _verificandoMatricula = false;
        _matriculaErroInline = null;
      });
      return;
    }
    setState(() {
      _verificandoMatricula = true;
      _matriculaErroInline = null;
    });
    _debounceMatricula = Timer(const Duration(milliseconds: 550), () async {
      if (!mounted) return;
      try {
        final livre =
            await UsuarioRepository().matriculaDisponivelParaCadastro(t);
        if (!mounted) return;
        setState(() {
          _verificandoMatricula = false;
          _matriculaErroInline =
              livre ? null : 'Esta matrícula já está em uso.';
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _verificandoMatricula = false;
          _matriculaErroInline =
              'Não foi possível verificar a matrícula. Tente de novo.';
        });
      }
    });
  }

  Future<void> _cadastrar() async {
    _erro = null;
    if (!_formKey.currentState!.validate()) return;
    if (_matriculaBloqueiaEnvio) return;
    setState(() => _loading = true);
    try {
      final email = _emailController.text.trim();
      final nome = _nomeController.text.trim();
      final matricula = _matriculaController.text.trim();
      final repo = UsuarioRepository();
      final bool matriculaLivre;
      try {
        matriculaLivre = await repo.matriculaDisponivelParaCadastro(matricula);
      } catch (_) {
        if (mounted) {
          setState(() {
            _erro = 'Não foi possível validar a matrícula. '
                'Se o problema continuar, avise o suporte (função matricula_cadastro_disponivel no Supabase).';
            _loading = false;
          });
        }
        return;
      }
      if (!matriculaLivre) {
        if (mounted) {
          setState(() {
            _erro =
                'Já existe um usuário cadastrado com esta matrícula. Use outra matrícula ou procure o suporte.';
            _loading = false;
          });
        }
        return;
      }
      final res = await Supabase.instance.client.auth.signUp(
        email: email,
        password: _senhaController.text,
        data: {
          'nome': nome,
          'matricula': matricula,
        },
      );
      // Não usar `if (!mounted) return` aqui: o AuthWrapper pode já ter trocado para
      // LoggedInWrapper (onAuthStateChange) e desmontado esta tela — createUsuario e o popup ainda devem rodar.
      var authUserId = res.user?.id ??
          res.session?.user.id ??
          Supabase.instance.client.auth.currentUser?.id;
      for (var i = 0; i < 20 && authUserId == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        authUserId = res.user?.id ??
            res.session?.user.id ??
            Supabase.instance.client.auth.currentUser?.id;
      }
      try {
        await repo.createUsuario(UsuarioModel(
          id: authUserId,
          nome: nome,
          email: email,
          matricula: matricula,
          perfilSistema: 'pendente_aprovacao',
          modulosLiberados: const [],
          modulosSolicitados: const [],
        ));
      } catch (e) {
        final msg = e.toString();
        if (msg.contains('Já existe um usuário cadastrado')) {
          await Supabase.instance.client.auth.signOut();
          widget.onCadastroFalhouMostrarLogin
              ?.call(mensagemErroAuthAmigavel(msg));
          if (mounted) {
            setState(() {
              _erro = mensagemErroAuthAmigavel(msg);
              _loading = false;
            });
          }
          return;
        }
        // RLS ou confirmação de e-mail: perfil pode ser completado depois
      }
      final cadastroGerouSessao = res.session != null;
      if (mounted) setState(() => _loading = false);
      widget.onCadastroEnviadoIrParaLogin?.call(cadastroGerouSessao);
      try {
        if (cadastroGerouSessao) {
          await Supabase.instance.client.auth.signOut();
        }
      } finally {
        widget.onPosCadastroEncerrouSessao?.call();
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
          _erro = mensagemErroAuthAmigavel(e.toString());
          _loading = false;
        });
      }
    }
    if (mounted && _loading) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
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
                    'Criar conta',
                    style: TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nomeController,
                    textCapitalization: TextCapitalization.words,
                    decoration: authInputDecoration(
                      labelText: 'Nome',
                      hintText: 'Seu nome completo',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Informe o nome';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _matriculaController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    onChanged: _agendarVerificacaoMatricula,
                    decoration: authInputDecoration(
                      labelText: 'Matrícula',
                      hintText: 'Número da matrícula funcional',
                      suffixIcon: _verificandoMatricula &&
                              _matriculaController.text.trim().isNotEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Informe a matrícula';
                      }
                      return null;
                    },
                  ),
                  if (_matriculaErroInline != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _matriculaErroInline!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: authInputDecoration(
                      labelText: 'E-mail',
                      hintText: 'seu@email.com',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Informe o e-mail';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _senhaController,
                    obscureText: true,
                    decoration: authInputDecoration(
                      labelText: 'Senha',
                      hintText: 'Mínimo 6 caracteres',
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Informe a senha';
                      if (v.length < 6) {
                        return 'Senha deve ter no mínimo 6 caracteres';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirmarSenhaController,
                    obscureText: true,
                    decoration: authInputDecoration(
                      labelText: 'Confirmar senha',
                      hintText: 'Repita a senha',
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Confirme a senha';
                      if (v != _senhaController.text) {
                        return 'As senhas não conferem';
                      }
                      return null;
                    },
                  ),
                  if (_erro != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _erro!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 20),
                  authPrimaryButton(
                    onPressed: _cadastrar,
                    label: 'CRIAR CONTA',
                    loading: _loading,
                    enabled: !_matriculaBloqueiaEnvio,
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Já tem conta? ',
                          style:
                              TextStyle(color: Color(0xFF6B7280), fontSize: 14),
                        ),
                        authTextLink(
                          text: 'Entrar',
                          onTap: widget.onNavigateToLogin ?? () {},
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
}
