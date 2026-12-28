import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Crisp 3-card VeSec onboarding carousel highlighting Velocity, Security, and AMOLED design.
class VesecOnboardingDialog extends StatefulWidget {
  const VesecOnboardingDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(context: context, builder: (_) => const VesecOnboardingDialog());
  }

  @override
  State<VesecOnboardingDialog> createState() => _VesecOnboardingDialogState();
}

class _VesecOnboardingDialogState extends State<VesecOnboardingDialog> {
  final _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = [
      (Icons.bolt_rounded, ModStrings.onboardingTitle1, ModStrings.onboardingDesc1, const Color(0xFF00E5FF)),
      (Icons.shield_outlined, ModStrings.onboardingTitle2, ModStrings.onboardingDesc2, const Color(0xFF2979FF)),
      (Icons.dark_mode_outlined, ModStrings.onboardingTitle3, ModStrings.onboardingDesc3, Colors.tealAccent),
    ];

    return Dialog(
      backgroundColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: SizedBox(
        width: 360,
        height: 290,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: slides.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) {
                    final s = slides[i];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(s.$1, size: 52, color: s.$4),
                        const SizedBox(height: 16),
                        Text(
                          s.$2,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.$3,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, color: Colors.white70),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  slides.length,
                  (i) => Container(
                    width: _page == i ? 18 : 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: _page == i ? const Color(0xFF00E5FF) : Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    if (_page < slides.length - 1) {
                      // ignore: discarded_futures
                      _pageController.nextPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
                    } else {
                      Navigator.of(context).pop();
                    }
                  },
                  child: Text(_page == slides.length - 1 ? ModStrings.getStarted : '→'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
