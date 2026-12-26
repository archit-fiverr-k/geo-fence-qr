import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/constants/api_constants.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/app_theme.dart';
import '../../../../theme/components.dart';
import '../providers/auth_provider.dart';

/// One sign-in for students and faculty; the server decides which home to show.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _id.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authNotifierProvider.notifier).login(_id.text.trim(), _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authNotifierProvider);
    final busy = auth.isLoading && auth.isInitialized;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(kGutter, 24, kGutter, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                                color: AppColors.brand, borderRadius: BorderRadius.circular(AppTheme.controlRadius)),
                            child: const Icon(Icons.fact_check_outlined, color: AppColors.onBrand, size: 22),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Attendence', style: AppText.heading),
                                Text('Department of Computer Science', style: AppText.bodyMuted),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Panel(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('Sign in', style: AppText.pageTitle),
                            const SizedBox(height: 4),
                            const Text('Students and faculty use the same sign-in.', style: AppText.bodyMuted),
                            const SizedBox(height: 24),
                            if (auth.errorMessage != null) ...[
                              Notice(auth.errorMessage!),
                              const SizedBox(height: 16),
                            ],
                            LabeledField(
                                label: 'Email, roll number or employee ID',
                                child: TextFormField(
                                  controller: _id,
                                  enabled: !busy,
                                  autofillHints: const [AutofillHints.username],
                                  keyboardType: TextInputType.emailAddress,
                                  autocorrect: false,
                                  textInputAction: TextInputAction.next,
                                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your email or ID.' : null,
                                )),
                            const SizedBox(height: 16),
                            LabeledField(
                                label: 'Password',
                                child: TextFormField(
                                  controller: _password,
                                  enabled: !busy,
                                  obscureText: _obscure,
                                  autofillHints: const [AutofillHints.password],
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: InputDecoration(
                                    suffixIcon: IconButton(
                                      tooltip: _obscure ? 'Show password' : 'Hide password',
                                      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                                      onPressed: () => setState(() => _obscure = !_obscure),
                                    ),
                                  ),
                                  validator: (v) => (v == null || v.isEmpty) ? 'Enter your password.' : null,
                                )),
                            const SizedBox(height: 24),
                            FilledButton(
                              onPressed: busy ? null : _submit,
                              child: busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Text('Sign in'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (ApiConstants.portalUrl.isEmpty)
                        const Text('New student? Register on the attendance website first.',
                            style: AppText.small, textAlign: TextAlign.center)
                      else
                        TextButton(
                          onPressed: () => launchUrl(Uri.parse('${ApiConstants.portalUrl}/register'),
                              mode: LaunchMode.externalApplication),
                          child: const Text('New student? Register on the website'),
                        ),
                      const SizedBox(height: 8),
                      const Text(
                        'Forgot your password? Ask your head of department to reset it.',
                        style: AppText.small,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: kGutter),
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
