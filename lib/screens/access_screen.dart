import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../widgets.dart';
import '../services/auth_service.dart';

class AccessScreen extends StatefulWidget {
  const AccessScreen({super.key, required this.auth});

  final AuthService auth;

  @override
  State<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends State<AccessScreen> {
  static const _rememberEmailKey = 'rememberEmail';

  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _submitting = false;
  bool _isPasswordHidden = true;
  bool _rememberEmail = false;
  bool _emailEdited = false;
  bool _rememberEmailChanged = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _restoreRememberedEmail();
  }

  Future<void> _restoreRememberedEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_rememberEmailKey);
      if (!mounted ||
          _emailEdited ||
          _rememberEmailChanged ||
          _submitting ||
          saved == null ||
          saved.isEmpty) {
        return;
      }
      _email.text = saved;
      setState(() => _rememberEmail = true);
    } catch (_) {
      // The account form still works if preferences are unavailable.
    }
  }

  Future<void> _saveRememberedEmail(String? email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (email == null) {
        await prefs.remove(_rememberEmailKey);
      } else {
        await prefs.setString(_rememberEmailKey, email);
      }
    } catch (_) {
      // Saving an optional preference does not affect authentication.
    }
  }

  void _setRememberEmail(bool? value) {
    final remember = value ?? false;
    _rememberEmailChanged = true;
    setState(() => _rememberEmail = remember);
    if (!remember) _saveRememberedEmail(null);
  }

  Future<void> _continue() async {
    if (_submitting || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _submitting = true;
    });
    final email = _email.text.trim();
    final rememberEmail = _rememberEmail;
    try {
      if (_signUp) {
        await widget.auth.signUp(email, _password.text);
      } else {
        await widget.auth.login(email, _password.text);
      }
      await _saveRememberedEmail(rememberEmail ? email : null);
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not sign in. Try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _toggleAccountMode() {
    _password.clear();
    setState(() {
      _signUp = !_signUp;
      _isPasswordHidden = true;
      _error = null;
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final signUp = _signUp;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(signUp ? 'Sign up' : 'Watchlist'),
        leading: signUp
            ? BackButton(onPressed: _submitting ? () {} : _toggleAccountMode)
            : null,
      ),
      body: ScreenBody(
        children: [
          const SizedBox(height: gap),
          Align(
            alignment: Alignment.centerLeft,
            child: Image.asset('assets/images/watchlist-mark.png', width: 56),
          ),
          const SizedBox(height: gap),
          Text(
            signUp ? 'Create an account' : 'Welcome to Watchlist',
            style: textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            signUp
                ? 'Start building your movie list.'
                : 'Discover movies and save your next watch.',
            style: const TextStyle(color: muted),
          ),
          const SizedBox(height: 24),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _email,
                  enabled: !_submitting,
                  decoration: const InputDecoration(labelText: 'Email'),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _emailEdited = true,
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (email.isEmpty) return 'Email is required';
                    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                        .hasMatch(email)) {
                      return 'Enter a valid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: gap),
                TextFormField(
                  controller: _password,
                  enabled: !_submitting,
                  obscureText: _isPasswordHidden,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    helperText: signUp ? 'At least 6 characters' : null,
                    suffixIcon: IconButton(
                      tooltip: _isPasswordHidden
                          ? 'Show password'
                          : 'Hide password',
                      icon: Icon(
                        _isPasswordHidden
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: _submitting
                          ? null
                          : () => setState(
                              () => _isPasswordHidden = !_isPasswordHidden,
                            ),
                    ),
                  ),
                  onFieldSubmitted: (_) => _continue(),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Password is required';
                    }
                    if (signUp && value.length < 6) {
                      return 'Use at least 6 characters';
                    }
                    return null;
                  },
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Remember email'),
                  value: _rememberEmail,
                  onChanged: _submitting ? null : _setRememberEmail,
                ),
                const SizedBox(height: gap),
                if (_submitting) const LinearProgressIndicator(),
                if (_error case final message?)
                  Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                FilledButton(
                  onPressed: _submitting ? null : _continue,
                  child: Text(signUp ? 'Create account' : 'Log in'),
                ),
                TextButton(
                  onPressed: _submitting ? null : _toggleAccountMode,
                  child: Text(
                    signUp ? 'Already registered? Log in' : 'New here? Sign up',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
