import 'package:flutter/material.dart';

import '../../../core/widgets/animations.dart';

/// A locked-away workshop that only appears once at least three tiles are
/// cleared in every level.
/// It is styled as a premium mystery tile: deep violet panelling, gold trim,
/// rivets and a glowing core.
class SecretStudioCard extends StatelessWidget {
  const SecretStudioCard({required this.onOpen, super.key});

  final VoidCallback onOpen;

  static const Color _gold = Color(0xFFFFC400);
  static const Color _deep = Color(0xFF1E1046);

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Semantics(
      button: true,
      label:
          'Secret Studio unlocked. Open the free coding playground to build '
          'your own HTML and CSS page.',
      child: PressableScale(
        onTap: onOpen,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: _gold, width: 3),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Color(0xFF241452),
                Color(0xFF5B2ED6),
                Color(0xFFC13AC9),
              ],
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: _gold.withValues(alpha: 0.32),
                blurRadius: 26,
                spreadRadius: 2,
              ),
              const BoxShadow(
                color: _deep,
                offset: Offset(0, 9),
                blurRadius: 0,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(23),
            child: Stack(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 18, 20),
                  child: Row(
                    children: <Widget>[
                      PulsingGlow(
                        maxScale: 1.07,
                        duration: const Duration(milliseconds: 1700),
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(17),
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: <Color>[
                                Color(0xFFFFE97A),
                                Color(0xFFF5A300),
                              ],
                            ),
                            border: Border.all(
                              color: const Color(0xFF8A5A00),
                              width: 2,
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: const Color(0xFFFFC400)
                                    .withValues(alpha: 0.55),
                                blurRadius: 16,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.terminal_rounded,
                            size: 30,
                            color: Color(0xFF3B2200),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _gold,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'UNLOCKED',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: const Color(0xFF3B2200),
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.9,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Secret Studio',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '3 tiles cleared in every level. Build any page.',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.16),
                          border: Border.all(
                            color: _gold.withValues(alpha: 0.75),
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          color: _gold,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(19),
                          border: Border(
                            top: BorderSide(
                              color: Colors.white.withValues(alpha: 0.32),
                              width: 2,
                            ),
                            left: BorderSide(
                              color: Colors.white.withValues(alpha: 0.32),
                              width: 2,
                            ),
                            bottom: BorderSide(
                              color: Colors.black.withValues(alpha: 0.28),
                              width: 2,
                            ),
                            right: BorderSide(
                              color: Colors.black.withValues(alpha: 0.28),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const Positioned(top: 11, left: 11, child: _Rivet()),
                const Positioned(top: 11, right: 11, child: _Rivet()),
                const Positioned(bottom: 11, left: 11, child: _Rivet()),
                const Positioned(bottom: 11, right: 11, child: _Rivet()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Rivet extends StatelessWidget {
  const _Rivet();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFFFD54F),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
    );
  }
}
