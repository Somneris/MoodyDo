import 'package:flutter/material.dart';
import '../algorithm/greeting_engine.dart';
import '../theme/app_theme.dart';

class GreetingHeader extends StatefulWidget {
  const GreetingHeader({
    super.key,
    required this.userName,
    required this.context_,
  });

  final String userName;
  final DayContext context_;

  @override
  State<GreetingHeader> createState() => _GreetingHeaderState();
}

class _GreetingHeaderState extends State<GreetingHeader> {
  late final String _phrase = GreetingEngine.pick(widget.context_);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.wb_sunny_rounded, color: AppColors.amber, size: 18),
        const SizedBox(width: 6),
        Flexible(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.15),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            ),
            child: Text(
              _phrase,
              key: ValueKey(_phrase),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.headline.copyWith(fontSize: 19),
            ),
          ),
        ),
      ],
    );
  }
}
