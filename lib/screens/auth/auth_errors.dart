import 'package:gotrue/gotrue.dart';

import '../../config/supabase_public.dart';

/// Mensagem no topo do login após cadastro ou quando o perfil ainda está pendente.
const mensagemCadastroAguardaAdministrador =
    'Solicitação de cadastro foi enviada ao Administrador';

/// Login bloqueado quando o administrador desativou o cadastro em `usuarios.situacao`.
const mensagemAcessoDesativado =
    'Seu acesso ao sistema foi desativado. Entre em contato com o administrador.';

/// Falha ao chamar o Auth no navegador (rede, DNS, bloqueio — não é senha incorreta).
String mensagemErroRedeSupabaseLoginText() =>
    'Não foi possível conectar ao servidor de autenticação (Supabase). '
    'Em outra aba do celular, abra: $kSupabaseAuthHealthUrl — se não carregar um JSON com "version", '
    'este aparelho ou a rede (5G, DNS privado, VPN, firewall) não está alcançando o Supabase. '
    'Tente Wi‑Fi, desligue «DNS privado» (Android: Rede e Internet → DNS privado → Desligado) ou avise o TI.';

/// Converte [AuthException] (incl. senha fraca com motivos) em texto amigável em português.
String mensagemErroAuthDeExcecao(AuthException e) {
  if (e is AuthWeakPasswordException) {
    final r = e.reasons;
    if (r.isNotEmpty) return r.join(' ');
    return 'A senha deve ter no mínimo 6 caracteres e atender às regras do sistema.';
  }
  return mensagemErroAuthAmigavel(e.message, code: e.code);
}

/// Indica que a API reclamou especificamente de tamanho/regra de senha (cadastro/redefinição),
/// e não apenas porque a mensagem contém a palavra "password".
bool _mensagemERegraDeTamanhoOuForcaSenha(String m) {
  return m.contains('weak_password') ||
      m.contains('too short') ||
      m.contains('too weak') ||
      (m.contains('at least') && m.contains('6')) ||
      (m.contains('minimum') && m.contains('6')) ||
      (m.contains('mínimo') && m.contains('6')) ||
      (m.contains('minimo') && m.contains('6')) ||
      (m.contains('character') && m.contains('6')) ||
      (m.contains('caracter') && m.contains('6')) ||
      (m.contains('less than') && m.contains('6'));
}

/// Mensagens em que e-mail/senha estão incorretos ou a sessão não bate (não é regra de tamanho).
bool _mensagemIndicaCredenciaisInvalidas(String m) {
  return m.contains('invalid login') ||
      m.contains('invalid email or password') ||
      m.contains('invalid credentials') ||
      m.contains('invalid credential') ||
      m.contains('wrong password') ||
      m.contains('incorrect password') ||
      m.contains('invalid_grant') ||
      (m.contains('invalid') && m.contains('password') && m.contains('email')) ||
      m.contains('email ou senha') ||
      m.contains('does not match') ||
      m.contains('do not match') ||
      m.contains('could not') && m.contains('authenticate');
}

/// Campos ausentes / cliente exige e-mail e senha (comum com autofill no navegador móvel).
bool _mensagemIndicaEmailSenhaAusentes(String m) {
  return (m.contains('must provide') && m.contains('password')) ||
      (m.contains('email and password') && m.contains('required')) ||
      (m.contains('provide either an email') && m.contains('password')) ||
      m.contains('phone number and a password');
}

bool _mensagemIndicaFalhaDeRedeOuFetch(String m) {
  return m.contains('failed to fetch') ||
      m.contains('clientexception') ||
      m.contains('authretryablefetchexception') ||
      m.contains('xmlhttprequest error') ||
      m.contains('networkerror') ||
      m.contains('err_network') ||
      m.contains('connection refused') ||
      m.contains('connection reset') ||
      m.contains('socketexception') ||
      m.contains('handshakeexception') ||
      m.contains('timed out') ||
      m.contains('tempo esgotado') ||
      (m.contains('os error') && m.contains('host lookup failed'));
}

/// Converte mensagens de erro do Supabase para texto amigável em português.
///
/// [code] vem de [AuthException.code] (API Auth v2), quando disponível.
String mensagemErroAuthAmigavel(String mensagem, {String? code}) {
  var raw = mensagem.trim();
  if (raw.startsWith('Exception:')) {
    raw = raw.substring('Exception:'.length).trim();
  }
  if (raw.startsWith('PostgrestException')) {
    final msgMatch = RegExp(r'message:\s*([^,)]+)').firstMatch(raw);
    if (msgMatch != null) {
      raw = msgMatch.group(1)?.trim().replaceAll('"', '') ?? raw;
    }
  }
  final m = raw.toLowerCase();
  final c = code?.toLowerCase();

  if (_mensagemIndicaFalhaDeRedeOuFetch(m)) {
    return mensagemErroRedeSupabaseLoginText();
  }

  if (c == 'weak_password' || c == 'same_password') {
    return 'A senha deve ter no mínimo 6 caracteres e atender às regras do sistema.';
  }
  if (c == 'invalid_credentials' ||
      c == 'user_banned' ||
      c == 'email_not_confirmed') {
    if (c == 'email_not_confirmed') {
      return 'Confirme seu e-mail antes de entrar. Verifique sua caixa de entrada e o spam.';
    }
    if (c == 'user_banned') {
      return 'Esta conta foi bloqueada. Entre em contato com o suporte.';
    }
    return 'E-mail ou senha inválidos. Verifique e tente novamente.';
  }

  if (m.contains('email rate limit') ||
      m.contains('rate limit exceeded') ||
      m.contains('over_email_send_rate_limit') ||
      m.contains('over_request_rate_limit') ||
      m.contains('too many requests')) {
    return 'Limite de tentativas atingido: o Supabase bloqueia temporariamente '
        'após muitos logins falhos ou vários e-mails de recuperação. '
        'Aguarde alguns minutos. No painel: Authentication → Rate Limits '
        '(em desenvolvimento dá para afrouxar).';
  }

  if (_mensagemIndicaCredenciaisInvalidas(m)) {
    return 'E-mail ou senha inválidos. Verifique e tente novamente.';
  }

  if (_mensagemIndicaEmailSenhaAusentes(m)) {
    return 'E-mail ou senha não foram enviados corretamente. '
        'Se o navegador preencheu a senha sozinho, toque uma vez no campo «Senha» '
        'para confirmar e tente ENTRAR de novo.';
  }

  if (m.contains('auth session missing')) {
    return 'O link de recuperação não gerou uma sessão válida (expirou ou o app não leu o link). '
        'Solicite outro e-mail em "Esqueci minha senha" e abra o link logo em seguida neste navegador.';
  }
  if (m.contains('email not confirmed') || m.contains('not confirmed')) {
    return 'Confirme seu e-mail antes de entrar. Verifique sua caixa de entrada e o spam.';
  }
  if (m.contains('already registered') || m.contains('already exists')) {
    return 'Este e-mail já está cadastrado. Faça login ou use "Esqueci minha senha".';
  }

  if (_mensagemERegraDeTamanhoOuForcaSenha(m)) {
    return 'A senha deve ter no mínimo 6 caracteres.';
  }

  if (m.contains('já existe um usuário cadastrado') ||
      m.contains('ja existe um usuario cadastrado')) {
    if (m.contains('e-mail') ||
        m.contains('email') ||
        m.contains('este e-mail')) {
      return 'Já existe uma conta com este e-mail. Faça login ou use «Esqueci minha senha».';
    }
    return 'Já existe um usuário cadastrado com estes dados. Verifique matrícula e e-mail ou fale com o suporte.';
  }
  return raw;
}
