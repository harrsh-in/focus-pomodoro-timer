import 'package:url_launcher/url_launcher.dart';

// GitHub Pages publishes it from docs/privacy-policy.md.
final _privacyPolicy = Uri.https(
  'harrsh-in.github.io',
  '/focus-pomodoro-timer/privacy-policy',
);

Future<void> openPrivacyPolicy() =>
    launchUrl(_privacyPolicy, mode: LaunchMode.externalApplication);
