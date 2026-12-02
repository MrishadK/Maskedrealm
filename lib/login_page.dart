import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'legal_data.dart';
import 'legal_page.dart';
import 'main.dart';
import 'main_nav.dart';
import 'theme/app_theme.dart';
import 'widgets/otaku_widgets.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _isLoading = false;
  bool _isPolicyAccepted = true;
  bool _showDebugLogin = false;
  bool _obscurePassword = true;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _navigateToHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const MainNav()),
    );
  }

  Future<bool> _checkInternet() async {
    final List<ConnectivityResult> connectivityResult =
        await Connectivity().checkConnectivity();

    if (connectivityResult.contains(ConnectivityResult.none) ||
        connectivityResult.isEmpty) {
      _showError('No internet connection. Please check your network.');
      return false;
    }
    return true;
  }

  Future<void> _googleSignIn() async {
    if (!await _checkInternet()) return;

    if (!_isPolicyAccepted) {
      _showError('Please accept the Privacy Policy & Terms to continue.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final webClientId = dotenv.env['GOOGLE_WEB_CLIENT_ID'];
      if (webClientId == null || webClientId.isEmpty) {
        throw 'Web Client ID missing in .env file';
      }

      final GoogleSignIn googleSignIn = GoogleSignIn(
        serverClientId: webClientId,
      );

      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final googleAuth = await googleUser.authentication;
      final accessToken = googleAuth.accessToken;
      final idToken = googleAuth.idToken;

      if (idToken == null) throw 'No ID Token found from Google.';

      await supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

      _navigateToHome();
    } catch (e) {
      if (mounted) {
        String msg = 'Google Sign-In Failed';
        if (e.toString().contains('10')) {
          msg = 'Config Error: SHA-1 Mismatch (Check Google Cloud Console)';
        } else if (e.toString().contains('12500')) {
          msg = 'Config Error: Missing Support Email in Google Cloud';
        }
        _showError('$msg: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _processDebugLogin() async {
    if (!await _checkInternet()) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    if (email.isEmpty || password.isEmpty) {
      _showError('Enter both email and password.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      await supabase.auth.signInWithPassword(email: email, password: password);
      _navigateToHome();
    } catch (e) {
      if (mounted) _showError('Debug Login Failed: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openLegal(String title, String content) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LegalPage(title: title, content: content),
      ),
    );
  }

  void _showError(String message) {
    showOtakuSnack(
      context,
      message,
      icon: Icons.error_outline_rounded,
      iconColor: context.otaku.danger,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            physics: const BouncingScrollPhysics(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Brand Seal
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: p.accent,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: p.accent.withValues(alpha: 0.28),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 34,
                    ),
                  )
                          .animate()
                          .scale(
                            begin: const Offset(0.8, 0.8),
                            duration: 500.ms,
                            curve: Curves.easeOutBack,
                          )
                          .fadeIn(),
                      const SizedBox(height: 22),

                      Text(
                        'OTAKUREALM',
                        style: AppTheme.editorialFont(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: p.textPrimary,
                          letterSpacing: 6,
                        ),
                      ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.15),
                      const SizedBox(height: 8),
                      Text(
                        'Your Personal Anime Sanctuary',
                        style: AppTheme.bodyFont(
                          color: p.textSecondary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ).animate().fadeIn(delay: 180.ms),

                      const SizedBox(height: 26),

                      // Feature highlights strip
                      Row(
                        children: [
                          _featurePill(p, Icons.explore_rounded, 'Discover'),
                          const SizedBox(width: 8),
                          _featurePill(p, Icons.bookmarks_rounded, 'Vault'),
                          const SizedBox(width: 8),
                          _featurePill(p, Icons.sports_esports_rounded, 'Arcade'),
                        ],
                      ).animate().fadeIn(delay: 240.ms),

                      const SizedBox(height: 26),

                      // Glass Auth Card
                      OtakuGlass(
                        padding: const EdgeInsets.all(24),
                        borderRadius: BorderRadius.circular(26),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Enter the Realm',
                              textAlign: TextAlign.center,
                              style: AppTheme.displayFont(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Sync your watchlist, stats, and progress seamlessly across devices.',
                              textAlign: TextAlign.center,
                              style: AppTheme.bodyFont(
                                fontSize: 13,
                                color: p.textSecondary,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 26),

                            // Google Sign-In CTA
                            OtakuPressable(
                              haptic: true,
                              onTap: _isLoading ? null : _googleSignIn,
                              child: Container(
                                height: 56,
                                decoration: BoxDecoration(
                                  color: p.accent,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: p.accent.withValues(alpha: 0.28),
                                      blurRadius: 14,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(5),
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Image.asset(
                                              'assets/google_logo.png',
                                              height: 16,
                                              width: 16,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            'Continue with Google',
                                            style: AppTheme.bodyFont(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Policy Consent Row
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: Checkbox(
                                    value: _isPolicyAccepted,
                                    activeColor: p.accent,
                                    checkColor: Colors.white,
                                    side: BorderSide(
                                      color: p.textMuted,
                                      width: 1.5,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    onChanged: (val) => setState(
                                      () => _isPolicyAccepted = val ?? false,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        'I agree to the ',
                                        style: AppTheme.bodyFont(
                                          color: p.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: () => _openLegal(
                                          'Privacy Policy',
                                          privacyPolicyText,
                                        ),
                                        child: Text(
                                          'Privacy Policy',
                                          style: AppTheme.bodyFont(
                                            color: p.textPrimary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ).copyWith(
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        ' & ',
                                        style: AppTheme.bodyFont(
                                          color: p.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: () => _openLegal(
                                          'Terms & Conditions',
                                          termsConditionsText,
                                        ),
                                        child: Text(
                                          'Terms',
                                          style: AppTheme.bodyFont(
                                            color: p.textPrimary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ).copyWith(
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            if (kDebugMode) ...[
                              const SizedBox(height: 18),
                              Divider(color: p.border, height: 1),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: () => setState(
                                  () => _showDebugLogin = !_showDebugLogin,
                                ),
                                icon: Icon(
                                  _showDebugLogin
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.developer_mode_rounded,
                                  size: 16,
                                  color: p.textMuted,
                                ),
                                label: Text(
                                  _showDebugLogin
                                      ? 'Hide Developer Sign-In'
                                      : 'Developer Sign-In',
                                  style: AppTheme.bodyFont(
                                    color: p.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (_showDebugLogin) ...[
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  style: AppTheme.bodyFont(
                                    color: p.textPrimary,
                                    fontSize: 14,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Developer Email',
                                    prefixIcon: Icon(
                                      Icons.alternate_email_rounded,
                                      size: 18,
                                      color: p.textMuted,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  style: AppTheme.bodyFont(
                                    color: p.textPrimary,
                                    fontSize: 14,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Password',
                                    prefixIcon: Icon(
                                      Icons.lock_outline_rounded,
                                      size: 18,
                                      color: p.textMuted,
                                    ),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 18,
                                        color: p.textMuted,
                                      ),
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton(
                                  onPressed:
                                      _isLoading ? null : _processDebugLogin,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: p.textPrimary,
                                    side: BorderSide(color: p.border),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: Text(
                                    'Sign In with Credentials',
                                    style: AppTheme.bodyFont(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ).animate().fadeIn(delay: 280.ms).slideY(begin: 0.08),
                    ],
                  ),
                ),
              ),
            ),
          ),
    );
  }

  Widget _featurePill(OtakuPalette p, IconData icon, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: p.accent),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyFont(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
