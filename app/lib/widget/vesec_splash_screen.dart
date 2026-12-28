import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Pure-black AMOLED splash widget animating the VeSec wordmark ("Velocity • Security").
class VesecSplashScreen extends StatelessWidget {
  const VesecSplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.75, end: 1.0),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          builder: (_, v, child) => Opacity(
            opacity: v.clamp(0.0, 1.0),
            child: Transform.scale(scale: v, child: child),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Color(0xFF00E5FF), Color(0xFF2979FF)],
                ).createShader(bounds),
                child: Text(
                  ModStrings.vesecBrand,
                  style: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                ModStrings.vesecSubtitle,
                style: const TextStyle(color: Colors.white60, fontSize: 14, letterSpacing: 1.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
