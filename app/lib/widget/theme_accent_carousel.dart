import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Horizontal swipe-to-preview carousel showing AMOLED bubble style & accent palettes.
class ThemeAccentCarousel extends StatelessWidget {
  final String activeStyle;
  final ValueChanged<String> onSelectStyle;

  const ThemeAccentCarousel({required this.activeStyle, required this.onSelectStyle, super.key});

  @override
  Widget build(BuildContext context) {
    final items = [
      (key: 'rounded', title: ModStrings.styleRounded, color: Colors.teal, radius: 16.0),
      (key: 'sharp', title: ModStrings.styleSharp, color: Colors.indigoAccent, radius: 4.0),
      (key: 'glass', title: ModStrings.styleGlass, color: Colors.cyanAccent, radius: 14.0),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Text(ModStrings.themeCarouselTitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey)),
        ),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final it = items[i];
              final selected = activeStyle == it.key;
              return GestureDetector(
                onTap: () => onSelectStyle(it.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 132,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: it.key == 'glass' ? Colors.white.withValues(alpha: 0.08) : Colors.black,
                    borderRadius: BorderRadius.circular(it.radius),
                    border: Border.all(
                      color: selected ? it.color : Colors.white.withValues(alpha: 0.14),
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 64,
                        height: 16,
                        decoration: BoxDecoration(color: it.color.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(it.radius / 2)),
                      ),
                      Text(it.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
