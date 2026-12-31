import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../shared/widgets/cyberpunk_background.dart';
import '../../../../shared/widgets/glow_card.dart';
import '../../domain/repositories/pin_repository.dart';
import '../providers/auth_providers.dart';
import '../providers/auth_state.dart';

class PinScreen extends ConsumerStatefulWidget {
  const PinScreen({super.key, required this.isSetup, this.isChange = false});

  final bool isSetup;
  final bool isChange;

  @override
  ConsumerState<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends ConsumerState<PinScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pinController = TextEditingController();
  final _confirmationController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    try {
      final notifier = ref.read(authProvider.notifier);
      if (widget.isSetup) {
        await notifier.setupPin(_pinController.text);
      } else if (widget.isChange) {
        await notifier.changePin(_pinController.text);
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('PIN atualizado.')));
        context.pop();
      } else {
        final result = await notifier.unlockWithPin(_pinController.text);
        if (!mounted) return;
        final message = switch (result) {
          PinVerificationResult.incorrect => 'PIN incorreto',
          PinVerificationResult.lockedOut =>
            'Muitas tentativas. Aguarde 30 segundos.',
          PinVerificationResult.notConfigured =>
            'PIN não configurado. Entre novamente com sua senha.',
          PinVerificationResult.success => null,
        };
        if (message != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
        }
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível acessar o PIN seguro.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final authState = ref.watch(authProvider);
    final isLoading = _isSubmitting || authState.status == AuthStatus.loading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('DAYHUB'),
        actions: [
          IconButton(
            icon: Icon(
              themeMode == ThemeMode.dark ? Icons.dark_mode : Icons.light_mode,
            ),
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          ),
        ],
      ),
      body: CyberpunkBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: GlowCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 4,
                            height: 28,
                            color: AppColors.accentRed,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            widget.isSetup
                                ? 'CRIAR PIN'
                                : widget.isChange
                                ? 'ALTERAR PIN'
                                : 'DESBLOQUEAR',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.isSetup
                            ? 'Crie um PIN de 6 dígitos para acessar o app neste dispositivo.'
                            : widget.isChange
                            ? 'Defina um novo PIN de 6 dígitos para este dispositivo.'
                            : 'Digite seu PIN para continuar.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _pinController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(PinCode.length),
                        ],
                        obscureText: true,
                        style: Theme.of(context).textTheme.bodyLarge,
                        decoration: const InputDecoration(
                          labelText: 'PIN DE 6 DÍGITOS',
                          counterText: '',
                        ),
                        validator: (value) =>
                            value == null || value.length != PinCode.length
                            ? 'O PIN deve ter 6 dígitos'
                            : null,
                      ),
                      if (widget.isSetup || widget.isChange) ...[
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _confirmationController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(PinCode.length),
                          ],
                          obscureText: true,
                          style: Theme.of(context).textTheme.bodyLarge,
                          decoration: const InputDecoration(
                            labelText: 'CONFIRME O PIN',
                            counterText: '',
                          ),
                          validator: (value) => value != _pinController.text
                              ? 'Os PINs não coincidem'
                              : null,
                        ),
                      ],
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 52,
                        child: isLoading
                            ? const Center(child: CircularProgressIndicator())
                            : ElevatedButton(
                                onPressed: _submit,
                                child: Text(
                                  widget.isSetup || widget.isChange
                                      ? 'SALVAR PIN'
                                      : 'DESBLOQUEAR',
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(letterSpacing: 1),
                                ),
                              ),
                      ),
                      if (!widget.isSetup && !widget.isChange)
                        TextButton(
                          onPressed: () async {
                            try {
                              await ref
                                  .read(authProvider.notifier)
                                  .resetPinWithPassword();
                            } on PlatformException {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Não foi possível redefinir o PIN seguro.',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          child: Text(
                            'Esqueci meu PIN — entrar com senha',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
