import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import 'auth_errors.dart';
import 'auth_layout.dart';
import 'auth_styles.dart';

/// Estilo do aviso no topo do cartão de login.
enum LoginAvisoTopoTipo {
  sucesso,
  informacao,
  erro,
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.onNavigateToRegister,
    this.onLoginSuccess,
    this.avisoTopo,
    this.avisoTopoTipo,
    this.onFecharAvisoTopo,
  });

  final VoidCallback? onNavigateToRegister;
  final VoidCallback? onLoginSuccess;

  /// Mensagem destacada (ex.: cadastro enviado, aguardando aprovação).
  final String? avisoTopo;

  /// Se omitido com [avisoTopo] preenchido, usa [LoginAvisoTopoTipo.informacao].
  final LoginAvisoTopoTipo? avisoTopoTipo;
  final VoidCallback? onFecharAvisoTopo;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _manterConectado = false;
  bool _obscurePassword = true;
  bool _loading = false;
  String? _erro;
  String? _avisoTopoLocal;
  LoginAvisoTopoTipo? _tipoAvisoTopoLocal;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!mounted) return;
    setState(() {
      _erro = null;
      _avisoTopoLocal = null;
      _tipoAvisoTopoLocal = null;
    });
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final email = _emailController.text.trim().toLowerCase();
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: _passwordController.text,
      );
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid != null) {
        try {
          final usuario = await UsuarioRepository().getUsuarioById(uid);
          if (usuario != null && usuario.isPendenteAprovacao) {
            await Supabase.instance.client.auth.signOut();
            if (mounted) {
              setState(() {
                _erro = null;
                _avisoTopoLocal = mensagemCadastroAguardaAdministrador;
                _tipoAvisoTopoLocal = LoginAvisoTopoTipo.sucesso;
                _loading = false;
              });
            }
            return;
          }
        } catch (_) {
          // Falha ao ler perfil: não bloqueia o login (RLS / rede).
        }
      }
      if (mounted) widget.onLoginSuccess?.call();
    } on AuthException catch (e) {
      final m = e.message.toLowerCase();
      final credencialInvalidaPeloAuth = m.contains('invalid login') ||
          m.contains('invalid email or password') ||
          m.contains('invalid credentials');
      if (credencialInvalidaPeloAuth && email.isNotEmpty) {
        try {
          final pendente =
              await UsuarioRepository().emailTemCadastroPendenteAprovacao(email);
          if (pendente && mounted) {
            setState(() {
              _erro = null;
              _avisoTopoLocal = mensagemCadastroAguardaAdministrador;
              _tipoAvisoTopoLocal = LoginAvisoTopoTipo.sucesso;
              _loading = false;
            });
            return;
          }
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          var msg = mensagemErroAuthAmigavel(e.message);
          if (kDebugMode) {
            msg = '$msg\n\n(Detalhe técnico: ${e.message})';
          }
          _erro = msg;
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
    if (mounted && _loading) setState(() => _loading = false);
  }

  void _fecharAvisosTopo() {
    widget.onFecharAvisoTopo?.call();
    if (mounted) {
      setState(() {
        _avisoTopoLocal = null;
        _tipoAvisoTopoLocal = null;
      });
    }
  }

  Future<void> _esqueciMinhaSenha() async {
    final email = _emailController.text.trim().toLowerCase();
    String? emailParaEnvio = email.isNotEmpty ? email : null;

    if (emailParaEnvio == null && mounted) {
      final controller = TextEditingController();
      final result = await showDialog<String>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Redefinir senha'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Informe o e-mail da sua conta. Enviaremos um link para redefinir a senha.',
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-mail',
                    hintText: 'seu@email.com',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (v) {
                    final t = v.trim().toLowerCase();
                    if (t.isNotEmpty) Navigator.of(context).pop(t);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () {
                  final e = controller.text.trim().toLowerCase();
                  if (e.isEmpty) return;
                  Navigator.of(context).pop(e);
                },
                child: const Text('Enviar'),
              ),
            ],
          );
        },
      );
      emailParaEnvio = result;
    }

    if (emailParaEnvio == null || emailParaEnvio.isEmpty) return;

    setState(() {
      _erro = null;
      _loading = true;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(emailParaEnvio);
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Se este e-mail estiver cadastrado, você receberá um link para redefinir a senha. Verifique a caixa de entrada e o spam.',
            ),
            duration: Duration(seconds: 6),
          ),
        );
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
    final textoAvisoTopo = widget.avisoTopo?.trim().isNotEmpty == true
        ? widget.avisoTopo!.trim()
        : _avisoTopoLocal?.trim().isNotEmpty == true
            ? _avisoTopoLocal!.trim()
            : null;
    final tipoAvisoTopo = widget.avisoTopo?.trim().isNotEmpty == true
        ? (widget.avisoTopoTipo ?? LoginAvisoTopoTipo.informacao)
        : (_tipoAvisoTopoLocal ?? LoginAvisoTopoTipo.sucesso);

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
                  if (textoAvisoTopo != null) ...[
                    _AvisoTopoLogin(
                      texto: textoAvisoTopo,
                      tipo: tipoAvisoTopo,
                      onFechar: _fecharAvisosTopo,
                    ),
                    const SizedBox(height: 16),
                  ],
                  const Text(
                    'Login',
                    style: TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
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
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _entrar(),
                    decoration: authInputDecoration(
                      labelText: 'Senha',
                      hintText: '••••••••',
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? 'Mostrar senha'
                            : 'Ocultar senha',
                        onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: const Color(0xFF6B7280),
                        ),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Informe a senha';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      SizedBox(
                        height: 24,
                        width: 24,
                        child: Checkbox(
                          value: _manterConectado,
                          onChanged: (v) =>
                              setState(() => _manterConectado = v ?? false),
                          activeColor: PedidoCertoTheme.brandNavy,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Mantenha-me conectado',
                        style:
                            TextStyle(color: Color(0xFF6B7280), fontSize: 14),
                      ),
                    ],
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
                    onPressed: _entrar,
                    label: 'ENTRAR',
                    loading: _loading,
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: authTextLink(
                      text: 'Esqueci minha senha',
                      onTap: _esqueciMinhaSenha,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Não tem conta? ',
                          style:
                              TextStyle(color: Color(0xFF6B7280), fontSize: 14),
                        ),
                        authTextLink(
                          text: 'Criar conta',
                          onTap: widget.onNavigateToRegister ?? () {},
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

class _AvisoTopoLogin extends StatelessWidget {
  const _AvisoTopoLogin({
    required this.texto,
    required this.tipo,
    this.onFechar,
  });

  final String texto;
  final LoginAvisoTopoTipo tipo;
  final VoidCallback? onFechar;

  @override
  Widget build(BuildContext context) {
    late final Color fundo;
    late final Color borda;
    late final Color corTexto;
    late final IconData icone;
    switch (tipo) {
      case LoginAvisoTopoTipo.sucesso:
        fundo = const Color(0xFFE8F5E9);
        borda = Colors.green.shade400;
        corTexto = const Color(0xFF1B5E20);
        icone = Icons.check_circle_outline;
        break;
      case LoginAvisoTopoTipo.erro:
        fundo = Colors.red.shade50;
        borda = Colors.red.shade200;
        corTexto = Colors.red.shade900;
        icone = Icons.error_outline;
        break;
      case LoginAvisoTopoTipo.informacao:
        fundo = Colors.amber.shade50;
        borda = Colors.amber.shade200;
        corTexto = Colors.amber.shade900;
        icone = Icons.info_outline;
        break;
    }
    return Material(
      color: fundo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borda),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icone, color: corTexto, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                texto,
                style: TextStyle(
                  color: corTexto,
                  fontSize: 14,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (onFechar != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 32,
                ),
                icon: Icon(Icons.close, color: corTexto, size: 20),
                onPressed: onFechar,
              ),
          ],
        ),
      ),
    );
  }
}
