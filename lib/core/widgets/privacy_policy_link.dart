import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../platform/haptics.dart';
import '../theme/app_typography.dart';

class PrivacyPolicyLink extends StatelessWidget {
  const PrivacyPolicyLink({super.key});

  static final _url = Uri.https(
    'harrsh-in.github.io',
    '/focus-pomodoro-timer/privacy-policy',
  );

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: withHaptic(
      () => launchUrl(_url, mode: LaunchMode.externalApplication),
    ),
    child: Text(
      'Privacy policy',
      style: AppTypography.of(context).bodySecondary
          .copyWith(decoration: TextDecoration.underline),
    ),
  );
}
