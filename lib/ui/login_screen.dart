import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/account.dart';
import '../api/api.dart';

/// Inicio de sesión y registro con la misma cuenta que la web.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_register) {
        final open = await Account.instance.register(_email.text, _password.text);
        if (!mounted) return;
        if (!open) {
          await showDialog<void>(
            context: context,
            builder: (d) => AlertDialog(
              title: const Text('Confirma tu correo'),
              content: Text(
                'Te hemos enviado un correo a ${_email.text.trim()}. '
                'Confirma la cuenta desde ese correo y luego inicia sesión aquí.',
              ),
              actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Entendido'))],
            ),
          );
          setState(() => _register = false);
          return;
        }
      } else {
        await Account.instance.login(_email.text, _password.text);
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'No se ha podido conectar. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(_register ? 'Crear cuenta' : 'Iniciar sesión')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Image.network(
                'https://content-sca.s3.us-east-005.backblazeb2.com/branding-images/5c2fa29a-6968-4963-8945-1d852011a8b7.png',
                height: 56,
                errorBuilder: (_, _, _) => const SizedBox(height: 56),
              ),
              const SizedBox(height: 16),
              Text(
                _register
                    ? 'Crea tu cuenta para guardar tus coplas favoritas y hacer tus listas.'
                    : 'Entra con la misma cuenta que usas en play.spotycai.com.',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || !v.contains('@') ? 'Escribe un correo válido' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => v == null || v.isEmpty
                    ? 'Escribe la contraseña'
                    : _register && v.length < 8
                    ? 'Mínimo 8 caracteres'
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _submit,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_register ? 'Crear cuenta' : 'Entrar'),
              ),
              if (!_register)
                TextButton(
                  onPressed: () => launchUrl(
                    Uri.parse('${SpotycaiApi.baseUrl}/forgot-password'),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('¿Has olvidado la contraseña?'),
                ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _register = !_register;
                        _error = null;
                      }),
                child: Text(_register ? '¿Ya tienes cuenta? Inicia sesión' : '¿No tienes cuenta? Regístrate'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
