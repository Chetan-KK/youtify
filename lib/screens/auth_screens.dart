import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../widgets/spotify_ui.dart';

class AccountAccessScreen extends StatelessWidget {
  const AccountAccessScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: spotifyBlack,
    appBar: AppBar(backgroundColor: spotifyBlack, elevation: 0),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
        child: Column(
          children: [
            const Spacer(),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset('assets/logo.png', width: 72, height: 72),
            ),
            const SizedBox(height: 24),
            const Text(
              'Millions of songs.\nFree on Youtify.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                letterSpacing: -.6,
                height: 1.15,
              ),
            ),
            const Spacer(),
            SpotifyPrimaryButton(
              label: 'Sign up free',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const SignupEmailScreen(),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SpotifyOutlinedButton(
              label: 'Log in',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Continue as guest',
                style: TextStyle(
                  color: spotifyMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class SignupEmailScreen extends StatefulWidget {
  const SignupEmailScreen({super.key});

  @override
  State<SignupEmailScreen> createState() => _SignupEmailScreenState();
}

class _SignupEmailScreenState extends State<SignupEmailScreen> {
  final _emailController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await AuthService.instance.requestOtp(
        email,
        purpose: 'signup',
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OtpVerificationScreen(
            email: email,
            purpose: 'signup',
            initialMessage: result.message,
            devOtp: result.devOtp,
          ),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: spotifyBlack,
    appBar: AppBar(
      backgroundColor: spotifyBlack,
      title: const Text(
        'Create account',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      centerTitle: true,
    ),
    body: Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SpotifyTextField(
            label: "What's your email?",
            controller: _emailController,
            hint: 'name@example.com',
            helper: "We'll send a 6-digit verification code to this email.",
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            autofocus: true,
            onSubmitted: (_) => _sendOtp(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(
              _error!,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 13),
            ),
          ],
          const SizedBox(height: 28),
          SpotifyPrimaryButton(
            label: 'Next',
            loading: _loading,
            onPressed: _sendOtp,
          ),
        ],
      ),
    ),
  );
}

class OtpVerificationScreen extends StatefulWidget {
  const OtpVerificationScreen({
    super.key,
    required this.email,
    required this.purpose,
    required this.initialMessage,
    this.devOtp,
  });

  final String email;
  final String purpose;
  final String initialMessage;
  final String? devOtp;

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  String _code = '';
  bool _loading = false;
  bool _resending = false;
  String? _error;
  String? _devOtp;
  late String _statusMessage;
  int _cooldown = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _statusMessage = widget.initialMessage;
    _devOtp = widget.devOtp;
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldown <= 1) {
        timer.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  Future<void> _verify() async {
    if (_code.length != 6) {
      setState(() => _error = 'Enter the 6-digit verification code.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (widget.purpose == 'login') {
        await AuthService.instance.verifyLoginOtp(widget.email, _code);
        if (!mounted) return;
        Navigator.popUntil(context, (route) => route.isFirst);
      } else if (widget.purpose == 'reset') {
        final verificationToken = await AuthService.instance.verifyResetOtp(
          widget.email,
          _code,
        );
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ResetPasswordScreen(
              email: widget.email,
              verificationToken: verificationToken,
            ),
          ),
        );
      } else {
        final verificationToken = await AuthService.instance.verifySignupOtp(
          widget.email,
          _code,
        );
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => SignupProfileScreen(
              email: widget.email,
              verificationToken: verificationToken,
            ),
          ),
        );
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    if (_cooldown > 0 || _resending) return;
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      final result = await AuthService.instance.requestOtp(
        widget.email,
        purpose: widget.purpose,
      );
      if (!mounted) return;
      setState(() {
        _statusMessage = result.message;
        _devOtp = result.devOtp;
      });
      _startCooldown();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: spotifyBlack,
    appBar: AppBar(
      backgroundColor: spotifyBlack,
      title: Text(
        widget.purpose == 'login' ? 'Log in' : 'Create account',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      centerTitle: true,
    ),
    body: Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Enter the 6-digit code',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Text(
            'Sent to ${widget.email}. $_statusMessage',
            style: const TextStyle(color: spotifyMuted, fontSize: 13),
          ),
          if (_devOtp != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: spotifySurface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: spotifyGreen.withValues(alpha: 0.4)),
              ),
              child: Text(
                'Dev OTP (SMTP not set): $_devOtp',
                style: const TextStyle(
                  color: spotifyGreen,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          SpotifyOtpInput(
            onChanged: (value) => setState(() => _code = value),
            onCompleted: (_) => _verify(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(
              _error!,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 13),
            ),
          ],
          const SizedBox(height: 28),
          SpotifyPrimaryButton(
            label: 'Verify code',
            loading: _loading,
            onPressed: _verify,
          ),
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              onPressed: _cooldown == 0 && !_resending ? _resend : null,
              child: Text(
                _cooldown > 0
                    ? 'Resend code in ${_cooldown}s'
                    : (_resending ? 'Sending...' : 'Resend code'),
                style: TextStyle(
                  color: _cooldown == 0 ? Colors.white : spotifyMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class SignupProfileScreen extends StatefulWidget {
  const SignupProfileScreen({
    super.key,
    required this.email,
    required this.verificationToken,
  });

  final String email;
  final String verificationToken;

  @override
  State<SignupProfileScreen> createState() => _SignupProfileScreenState();
}

class _SignupProfileScreenState extends State<SignupProfileScreen> {
  late final _emailAutofillController = TextEditingController(
    text: widget.email,
  );
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailAutofillController.dispose();
    _nameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    final name = _nameController.text.trim();
    final password = _passwordController.text;
    if (name.length < 2 || name.length > 60) {
      setState(() => _error = 'Display name must be 2 to 60 characters.');
      return;
    }
    if (!RegExp(r'^[a-zA-Z.-]+$').hasMatch(name)) {
      setState(
        () => _error =
            'Display name can only use a-z, A-Z, . and - (no spaces).',
      );
      return;
    }
    if (password.length < 8) {
      setState(() => _error = 'Use at least 8 characters for your password.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await AuthService.instance.register(
        verificationToken: widget.verificationToken,
        name: name,
        password: password,
      );
      TextInput.finishAutofillContext(shouldSave: true);
      if (!mounted) return;
      Navigator.popUntil(context, (route) => route.isFirst);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: spotifyBlack,
    appBar: AppBar(
      backgroundColor: spotifyBlack,
      title: const Text(
        'Create account',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      centerTitle: true,
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 0,
              height: 0,
              child: TextField(
                controller: _emailAutofillController,
                readOnly: true,
                autofillHints: const [
                  AutofillHints.email,
                  AutofillHints.username,
                ],
              ),
            ),
            SpotifyTextField(
              label: "What's your name?",
              controller: _nameController,
              hint: 'e.g. chetan-kk',
              helper: 'Unique name using a-z, A-Z, . and - only.',
              textInputAction: TextInputAction.next,
              autofocus: true,
            ),
            const SizedBox(height: 24),
            SpotifyTextField(
              label: 'Create a password',
              controller: _passwordController,
              obscure: true,
              helper: 'Use at least 8 characters.',
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              onSubmitted: (_) => _createAccount(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
                style: const TextStyle(color: Colors.orangeAccent, fontSize: 13),
              ),
            ],
            const SizedBox(height: 28),
            SpotifyPrimaryButton(
              label: 'Create account',
              loading: _loading,
              onPressed: _createAccount,
            ),
          ],
        ),
      ),
    ),
  );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  bool _sendingOtp = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Enter your email and password.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await AuthService.instance.login(email: email, password: password);
      TextInput.finishAutofillContext(shouldSave: true);
      if (!mounted) return;
      Navigator.popUntil(context, (route) => route.isFirst);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loginWithOtp() async {
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }

    setState(() {
      _sendingOtp = true;
      _error = null;
    });

    try {
      final result = await AuthService.instance.requestOtp(
        email,
        purpose: 'login',
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OtpVerificationScreen(
            email: email,
            purpose: 'login',
            initialMessage: result.message,
            devOtp: result.devOtp,
          ),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sendingOtp = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: spotifyBlack,
    appBar: AppBar(
      backgroundColor: spotifyBlack,
      title: const Text(
        'Log in',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      centerTitle: true,
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SpotifyTextField(
              label: 'Email',
              controller: _emailController,
              hint: 'name@example.com',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [
                AutofillHints.email,
                AutofillHints.username,
              ],
              autofocus: true,
            ),
            const SizedBox(height: 24),
            SpotifyTextField(
              label: 'Password',
              controller: _passwordController,
              obscure: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _login(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
                style: const TextStyle(color: Colors.orangeAccent, fontSize: 13),
              ),
            ],
            const SizedBox(height: 28),
            SpotifyPrimaryButton(
              label: 'Log in',
              loading: _loading,
              onPressed: _login,
            ),
            const SizedBox(height: 14),
            SpotifyOutlinedButton(
              label: _sendingOtp ? 'Sending code...' : 'Log in with email OTP',
              onPressed: _sendingOtp ? null : _loginWithOtp,
            ),
            const SizedBox(height: 14),
            Center(
              child: TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ForgotPasswordEmailScreen(
                        initialEmail: _emailController.text.trim(),
                      ),
                    ),
                  );
                },
                child: const Text(
                  'Forgot password?',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ForgotPasswordEmailScreen extends StatefulWidget {
  const ForgotPasswordEmailScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordEmailScreen> createState() =>
      _ForgotPasswordEmailScreenState();
}

class _ForgotPasswordEmailScreenState extends State<ForgotPasswordEmailScreen> {
  late final TextEditingController _emailController;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await AuthService.instance.requestOtp(
        email,
        purpose: 'reset',
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OtpVerificationScreen(
            email: email,
            purpose: 'reset',
            initialMessage: result.message,
            devOtp: result.devOtp,
          ),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: spotifyBlack,
    appBar: AppBar(
      backgroundColor: spotifyBlack,
      title: const Text(
        'Reset password',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      centerTitle: true,
    ),
    body: Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SpotifyTextField(
            label: "What's your email?",
            controller: _emailController,
            hint: 'name@example.com',
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofocus: true,
            onSubmitted: (_) => _sendCode(),
          ),
          const SizedBox(height: 10),
          const Text(
            'We will send a 6-digit verification code to reset your password.',
            style: TextStyle(color: spotifyMuted, fontSize: 12),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(
              _error!,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 13),
            ),
          ],
          const SizedBox(height: 28),
          SpotifyPrimaryButton(
            label: 'Send OTP',
            loading: _loading,
            onPressed: _sendCode,
          ),
        ],
      ),
    ),
  );
}

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    super.key,
    required this.email,
    required this.verificationToken,
  });

  final String email;
  final String verificationToken;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    if (password.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters.');
      return;
    }
    if (password != confirm) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final messenger = ScaffoldMessenger.of(context);
      await AuthService.instance.resetPassword(
        verificationToken: widget.verificationToken,
        password: password,
      );
      TextInput.finishAutofillContext(shouldSave: true);
      if (!mounted) return;
      Navigator.popUntil(context, (route) => route.isFirst);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Password updated successfully.')),
        );
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: spotifyBlack,
    appBar: AppBar(
      backgroundColor: spotifyBlack,
      title: const Text(
        'Set new password',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      centerTitle: true,
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Verified ${widget.email}',
            style: const TextStyle(
              color: spotifyGreen,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          SpotifyTextField(
            label: 'New password',
            controller: _passwordController,
            obscure: true,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            autofocus: true,
          ),
          const SizedBox(height: 8),
          const Text(
            'Use at least 8 characters.',
            style: TextStyle(color: spotifyMuted, fontSize: 12),
          ),
          const SizedBox(height: 20),
          SpotifyTextField(
            label: 'Confirm new password',
            controller: _confirmController,
            obscure: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _updatePassword(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(
              _error!,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 13),
            ),
          ],
          const SizedBox(height: 28),
          SpotifyPrimaryButton(
            label: 'Update password',
            loading: _loading,
            onPressed: _updatePassword,
          ),
        ],
      ),
    ),
  );
}
