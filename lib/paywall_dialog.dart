import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum PurchaseStatus {
  verified,
  notVerified,
  notPurchased,
}

class PaywallDialog extends StatefulWidget {
  final VoidCallback? onPurchaseSuccess;

  const PaywallDialog({super.key, this.onPurchaseSuccess});

  @override
  State<PaywallDialog> createState() => _PaywallDialogState();
}

class _PaywallDialogState extends State<PaywallDialog> {
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  PurchaseStatus? _status;
  bool _isLoading = false;

  Future<void> _launchSupportPage() async {
    final url = Uri.parse('https://buymeacoffee.com/inspiria?new=1');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
      widget.onPurchaseSuccess?.call();
    }
  }

  Future<void> _checkVerificationStatus(String email) async {
    final client = Supabase.instance.client;

    try {
      final result = await client
          .from('verified_purchases')
          .select()
          .eq('email', email)
          .eq('is_verified', true);

      setState(() {
        _isLoading = false;
        if (result.isNotEmpty) {
          _status = PurchaseStatus.verified;
        } else {
          _status = PurchaseStatus.notVerified;
        }
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _status = PurchaseStatus.notVerified;
      });

      _showDialog(context, "Error", "Failed to check verification status.");
    }
  }

  Future<void> _submitEmail() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      final String email = _emailController.text.trim();

      final client = Supabase.instance.client;

      try {
        // Check first if already exists
        final existing =
            await client.from('verified_purchases').select().eq('email', email);

        if (existing.isNotEmpty) {
          // Already submitted, check if verified
          final isVerified = existing.first['is_verified'] as bool? ?? false;
          setState(() {
            _status = isVerified
                ? PurchaseStatus.verified
                : PurchaseStatus.notVerified;
            _isLoading = false;
          });
          return;
        }

        // Insert new request
        await client.from('verified_purchases').insert({
          'email': email,
          'is_verified': false,
        });

        _checkVerificationStatus(email);
      } catch (e) {
        setState(() {
          _isLoading = false;
        });

        _showDialog(context, "Error", "Failed to submit email.");
      }
    }
  }

  void _showDialog(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
              onPressed: Navigator.of(context).pop, child: const Text("OK"))
        ],
      ),
    );
  }

  Widget _buildDialogContent() {
    switch (_status) {
      case PurchaseStatus.verified:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified, color: Colors.green.shade700, size: 64),
            const SizedBox(height: 16),
            const Text(
              'You are verified!',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.green),
            ),
            const SizedBox(height: 12),
            const Text(
              'Enjoy an uninterrupted, ad-free experience.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.white),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: Navigator.of(context).pop,
              icon: Icon(Icons.home),
              label: const Text("Back to App"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            )
          ],
        );

      case PurchaseStatus.notVerified:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Thanks for your support!\n\nWe’re currently verifying purchases manually. Please allow up to 24 hours for verification.',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            const Text(
              'If you have already paid and still see this message:',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            RichText(
              text: TextSpan(
                style: const TextStyle(color: Colors.black, fontSize: 14),
                children: [
                  const TextSpan(
                    text: '1. Use the same email to log in to MaskedRealm.\n',
                    style: TextStyle(
                        color: Colors.red, fontWeight: FontWeight.bold),
                  ),
                  const TextSpan(
                    text: '2. Screenshot your payment receipt and send it to ',
                    style: TextStyle(
                        color: Colors.red, fontWeight: FontWeight.bold),
                  ),
                  TextSpan(
                    text: 'inspireai77@gmail.com',
                    style: TextStyle(
                        color: Colors.blue, fontWeight: FontWeight.bold),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () async {
                        final mailto = Uri(
                          scheme: 'mailto',
                          path: 'inspireai77@gmail.com',
                        );
                        launchUrl(mailto);
                      },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: Navigator.of(context).pop,
                  child: const Text("Close"),
                ),
              ],
            )
          ],
        );

      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enjoy an ad-free experience! Your support helps us maintain and improve the app without showing intrusive ads.',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 20),
            const Text(
              'Support us to unlock ad-free mode:',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _launchSupportPage,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber, width: 1.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.support_agent_outlined, color: Colors.amber),
                    SizedBox(width: 8),
                    Text(
                      'Remove Ads',
                      style: TextStyle(
                        color: Colors.amber,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Already purchased? Verify your purchase below:',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Form(
              key: _formKey,
              child: TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'Enter your email',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your email';
                  }
                  if (!value.contains('@')) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _submitEmail,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text("Verify Purchase"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Thank you for supporting Inspiria — your contribution keeps the app clean and distraction-free!',
              style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic),
              textAlign: TextAlign.center,
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: const Text(
        'Thanks',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 20,
          color: Colors.blueAccent,
        ),
      ),
      content: Scrollbar(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                child: _buildDialogContent(),
              ),
      ),
      actions: _status == PurchaseStatus.verified ||
              _status == PurchaseStatus.notVerified
          ? []
          : [
              TextButton(
                onPressed: Navigator.of(context).pop,
                child: const Text('Maybe Later'),
              ),
            ],
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }
}
