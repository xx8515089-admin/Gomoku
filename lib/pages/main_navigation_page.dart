import 'package:flutter/material.dart';

import 'game_menu_page.dart';
import 'profile_records_page.dart';

class MainNavigationPage extends StatefulWidget {
  const MainNavigationPage({super.key});

  @override
  State<MainNavigationPage> createState() => MainNavigationPageState();
}

class MainNavigationPageState extends State<MainNavigationPage> {
  int _currentIndex = 0;

  final List<IconData> _navIcons = [
    Icons.sports_esports_rounded,
    Icons.person_rounded,
  ];

  final List<String> _navLabels = ['游戏大厅', '我的'];

  void selectTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF101218),
      body: IndexedStack(
        index: _currentIndex,
        children: const [GameMenuPage(), ProfileRecordsPage()],
      ),
      bottomNavigationBar: _ArcadeTabBar(
        currentIndex: _currentIndex,
        icons: _navIcons,
        labels: _navLabels,
        onTap: selectTab,
      ),
    );
  }
}

class _ArcadeTabBar extends StatelessWidget {
  final int currentIndex;
  final List<IconData> icons;
  final List<String> labels;
  final ValueChanged<int> onTap;

  const _ArcadeTabBar({
    required this.currentIndex,
    required this.icons,
    required this.labels,
    required this.onTap,
  });

  static const _bg = Color(0xFF101218);
  static const _panel = Color(0xFF171A23);
  static const _cyan = Color(0xFF22D3EE);
  static const _purple = Color(0xFFA78BFA);

  Color _accentFor(int index) {
    return switch (index) {
      0 => _cyan,
      _ => _purple,
    };
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return DecoratedBox(
      decoration: const BoxDecoration(color: _bg),
      child: SizedBox(
        height: 84 + bottomPadding,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 8, 12, 10 + bottomPadding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Container(
                height: 66,
                decoration: BoxDecoration(
                  color: _panel,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _accentFor(currentIndex).withValues(alpha: 0.16),
                      blurRadius: 18,
                      offset: const Offset(0, -2),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.36),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final tabWidth = constraints.maxWidth / icons.length;
                    final accent = _accentFor(currentIndex);

                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          left: currentIndex * tabWidth + 6,
                          top: 6,
                          width: tabWidth - 12,
                          height: 54,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.46),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.24),
                                  blurRadius: 16,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                        ),
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          left: currentIndex * tabWidth + (tabWidth - 38) / 2,
                          top: 0,
                          width: 38,
                          height: 3,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(3),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent,
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                        ),
                        Row(
                          children: List.generate(icons.length, (index) {
                            final isActive = index == currentIndex;
                            final itemAccent = _accentFor(index);

                            return Expanded(
                              child: _ArcadeTabItem(
                                icon: icons[index],
                                label: labels[index],
                                color: itemAccent,
                                isActive: isActive,
                                onTap: () => onTap(index),
                              ),
                            );
                          }),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcadeTabItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isActive;
  final VoidCallback onTap;

  const _ArcadeTabItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final inactiveColor = Colors.white.withValues(alpha: 0.44);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 180),
            style: TextStyle(
              color: isActive ? Colors.white : inactiveColor,
              fontSize: 11,
              fontWeight: isActive ? FontWeight.w900 : FontWeight.w700,
              letterSpacing: 0,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  scale: isActive ? 1.08 : 1.0,
                  child: Icon(
                    icon,
                    color: isActive ? color : inactiveColor,
                    size: 22,
                    shadows: isActive
                        ? [
                            Shadow(
                              color: color.withValues(alpha: 0.65),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                ),
                const SizedBox(height: 4),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
