import 'dart:io';

import 'package:collection/collection.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/debug/debug_page.dart';
import 'package:localsend_app/util/i18n.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/update_checker_helper.dart';
import 'package:localsend_app/widget/dialogs/share_vesec_dialog.dart';
import 'package:localsend_app/widget/dialogs/vesec_onboarding_dialog.dart';
import 'package:localsend_app/widget/local_send_logo.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:routerino/routerino.dart';
import 'package:url_launcher/url_launcher.dart';

part 'contributors.dart';

part 'packagers.dart';

part 'translators.dart';

final _translatorWithGithubRegex = RegExp(r'(.+) \(@([\w\-_]+)\)');

class AboutPage extends StatelessWidget {
  const AboutPage();

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(
        title: Text(ModStrings.aboutVesec),
      ),
      body: ResponsiveListView(
        padding: const EdgeInsets.symmetric(horizontal: 15),
        children: [
          const SizedBox(height: 20),
          const LocalSendLogo(withText: false),
          const SizedBox(height: 10),
          Text(
            '${ModStrings.vesecBrand} ${ModStrings.vesecVersion}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 1.5),
          ),
          Builder(
            builder: (_) {
              final rawSha = UpdateCheckerHelper.compiledBuildSha.trim();
              final shortSha = rawSha.length >= 7 ? rawSha.substring(0, 7) : (rawSha.isNotEmpty ? rawSha : 'local');
              final buildNum = UpdateCheckerHelper.compiledBuildNumber;
              final label = buildNum.isNotEmpty ? 'Build #$buildNum ($shortSha)' : ModStrings.buildShaLabel(shortSha);
              return Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 2),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.grey),
                  ),
                ),
              );
            },
          ),
          Text(
            ModStrings.vesecSubtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: primaryColor, fontWeight: FontWeight.w600, letterSpacing: 1.2),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () async => launchUrl(Uri.parse(ModStrings.vesecRepoUrl), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.code, size: 16),
                label: const Text('GitHub'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final rawSha = UpdateCheckerHelper.compiledBuildSha.trim();
                  final shortSha = rawSha.length >= 7 ? rawSha.substring(0, 7) : (rawSha.isNotEmpty ? rawSha : 'local');
                  final buildNum = UpdateCheckerHelper.compiledBuildNumber;
                  final buildTag = buildNum.isNotEmpty ? '#$buildNum • $shortSha' : shortSha;
                  final info = 'VeSec ${ModStrings.vesecVersion} ($buildTag) • ${Platform.operatingSystem} • Port 53317 • ${ModStrings.vesecRepoUrl}';
                  await Clipboard.setData(ClipboardData(text: info));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.buildInfoCopied)));
                  }
                },
                icon: const Icon(Icons.copy, size: 16),
                label: Text(ModStrings.copyBuildInfo),
              ),
              FilledButton.icon(
                onPressed: () async => ShareVesecDialog.open(context),
                icon: const Icon(Icons.qr_code_2, size: 16),
                label: Text(ModStrings.shareVesec),
              ),
              OutlinedButton.icon(
                onPressed: () async => VesecOnboardingDialog.open(context),
                icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                label: Text(ModStrings.showOnboarding),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'VeSec • Omar Hedaya ${DateTime.now().year} ©',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Text(t.aboutPage.description.join('\n\n')),
          const SizedBox(height: 20),
          Text(t.aboutPage.author, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text.rich(
            _buildContributor(
              label: 'Tien Nam Do (@Tienisto)',
              primaryColor: primaryColor,
            ),
          ),
          const SizedBox(height: 20),
          Text(t.aboutPage.contributors, style: const TextStyle(fontWeight: FontWeight.bold)),
          ..._contributors.map((contributor) {
            return Text.rich(
              _buildContributor(
                label: contributor,
                primaryColor: primaryColor,
              ),
            );
          }),
          const SizedBox(height: 20),
          Text(t.aboutPage.packagers, style: const TextStyle(fontWeight: FontWeight.bold)),
          Table(
            columnWidths: const {
              0: IntrinsicColumnWidth(),
              1: FlexColumnWidth(),
            },
            children: [
              ..._packagers.entries.map(
                (e) => TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Text(e.key),
                    ),
                    Text.rich(
                      TextSpan(
                        children: e.value.mapIndexed(
                          (index, translator) {
                            return _buildContributor(
                              label: translator,
                              primaryColor: primaryColor,
                              newLine: index != 0,
                            );
                          },
                        ).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(t.aboutPage.translators, style: const TextStyle(fontWeight: FontWeight.bold)),
          Table(
            columnWidths: const {
              0: IntrinsicColumnWidth(),
              1: FlexColumnWidth(),
            },
            children: [
              ..._translators.entries.map(
                (e) => TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Text(e.key.getLocaleName()),
                    ),
                    Text.rich(
                      TextSpan(
                        children: e.value.mapIndexed(
                          (index, translator) {
                            return _buildContributor(
                              label: translator,
                              primaryColor: primaryColor,
                              newLine: index != 0,
                            );
                          },
                        ).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextButton(
                onPressed: () async {
                  await launchUrl(Uri.parse('https://localsend.org'));
                },
                child: const Text('Homepage'),
              ),
              TextButton(
                onPressed: () async {
                  await launchUrl(Uri.parse('https://github.com/localsend/localsend'), mode: LaunchMode.externalApplication);
                },
                child: const Text('Source Code (Github)'),
              ),
              TextButton(
                onPressed: () async {
                  await launchUrl(Uri.parse('https://codeberg.org/localsend/localsend'), mode: LaunchMode.externalApplication);
                },
                child: const Text('Source Code (Codeberg)'),
              ),
              TextButton(
                onPressed: () async {
                  await launchUrl(Uri.parse('https://www.apache.org/licenses/LICENSE-2.0'));
                },
                child: const Text('Apache License 2.0'),
              ),
              TextButton(
                onPressed: () async {
                  await context.push(() => const LicensePage());
                },
                child: const Text('License Notices'),
              ),
              TextButton(
                onPressed: () async {
                  await context.push(() => const DebugPage());
                },
                child: const Text('Debugging'),
              ),
            ],
          ),
          const SizedBox(height: 50),
        ],
      ),
    );
  }
}

/// Displays the contributor name and links to their github profile.
InlineSpan _buildContributor({required String label, required Color primaryColor, bool newLine = false}) {
  final newLineStr = newLine ? '\n' : '';

  if (label.startsWith('@')) {
    // Only github name
    return TextSpan(
      text: '$newLineStr$label',
      style: TextStyle(color: primaryColor),
      recognizer: TapGestureRecognizer()
        ..onTap = () async {
          await launchUrl(Uri.parse('https://github.com/${label.substring(1)}'), mode: LaunchMode.externalApplication);
        },
    );
  }

  final match = _translatorWithGithubRegex.firstMatch(label);
  if (match != null) {
    // Full name and github name
    final fullName = match.group(1)!;
    final githubName = match.group(2)!;
    return TextSpan(
      children: [
        TextSpan(text: '$newLineStr$fullName'),
        const TextSpan(text: ' '),
        TextSpan(
          text: '@$githubName',
          style: TextStyle(color: primaryColor),
          recognizer: TapGestureRecognizer()
            ..onTap = () async {
              await launchUrl(Uri.parse('https://github.com/$githubName'), mode: LaunchMode.externalApplication);
            },
        ),
      ],
    );
  }

  // Only full name
  return TextSpan(text: '$newLineStr$label');
}
