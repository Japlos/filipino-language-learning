import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../models/gamification.dart';
import '../providers/gamification_provider.dart';

/// Lets the celebration pop up over any screen.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// Listens for newly earned rewards and celebrates them: a small "+XP" pill
/// for XP, and a short popup for a level-up or a new badge.
class CelebrationHost extends StatefulWidget {
  const CelebrationHost({super.key, required this.child});

  final Widget child;

  @override
  State<CelebrationHost> createState() => _CelebrationHostState();
}

class _CelebrationHostState extends State<CelebrationHost> {
  GamificationProvider? _provider;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.read<GamificationProvider>();
    if (!identical(provider, _provider)) {
      _provider?.removeListener(_onChange);
      _provider = provider..addListener(_onChange);
    }
  }

  @override
  void dispose() {
    _provider?.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final reward = _provider?.takePending();
    if (reward == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(reward));
  }

  void _show(Reward reward) {
    final navigator = rootNavigatorKey.currentState;
    if (navigator == null || !mounted) return;

    if (reward.xp > 0) {
      final overlay = navigator.overlay;
      if (overlay != null) {
        late OverlayEntry entry;
        entry = OverlayEntry(
          builder: (_) => _XpPill(
            text: reward.challengeTitle != null
                ? 'Daily challenge complete!  +${reward.xp} XP'
                : '+${reward.xp} XP',
            onDone: () => entry.remove(),
          ),
        );
        overlay.insert(entry);
      }
    }

    if (reward.newLevel != null || reward.badges.isNotEmpty) {
      navigator.push(
        DialogRoute<void>(
          context: navigator.context,
          builder: (_) => _RewardDialog(reward: reward),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _XpPill extends StatefulWidget {
  const _XpPill({required this.text, required this.onDone});

  final String text;
  final VoidCallback onDone;

  @override
  State<_XpPill> createState() => _XpPillState();
}

class _XpPillState extends State<_XpPill> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 15),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 65),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 20),
    ]).animate(_controller);
    _offset = Tween<Offset>(
      begin: const Offset(0, -0.8),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.15, curve: Curves.easeOut),
      ),
    );
    _controller.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FadeTransition(
              opacity: _opacity,
              child: SlideTransition(
                position: _offset,
                child: Material(
                  color: AppColors.blue,
                  elevation: 4,
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: AppColors.sun,
                          size: 20,
                        ),
                        Text(
                          widget.text,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RewardDialog extends StatelessWidget {
  const _RewardDialog({required this.reward});

  final Reward reward;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final newLevel = reward.newLevel;

    final title = newLevel != null
        ? 'Level up!'
        : reward.badges.length == 1
            ? 'Badge unlocked!'
            : 'Badges unlocked!';

    return AlertDialog(
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1.0),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.sun.withValues(alpha: 0.4),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  size: 44,
                  color: AppColors.blue,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (newLevel != null) ...[
              const SizedBox(height: 6),
              Text(
                'You reached Level $newLevel · ${LevelInfo.titleFor(newLevel)}',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(color: AppColors.blue),
              ),
            ],
            for (final badge in reward.badges) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.sun.withValues(alpha: 0.4),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(badge.icon, color: AppColors.blue, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          badge.title,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          badge.description,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Magaling!'),
        ),
      ],
    );
  }
}