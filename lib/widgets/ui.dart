import 'package:flutter/material.dart';

class MawaddaPalette {
  static const emerald = Color(0xFF0B3D2E);
  static const emeraldLight = Color(0xFF17664B);
  static const gold = Color(0xFFC5A45B);
  static const canvas = Color(0xFFFAF8F3);
  static const ink = Color(0xFF182A22);
  static const muted = Color(0xFF77847B);
  static const line = Color(0xFFE9E4D9);
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, required this.title, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
    child: Row(children: [
      Expanded(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(
            fontSize: 24, height: 1.25, fontWeight: FontWeight.w900,
            color: MawaddaPalette.ink, letterSpacing: -.3,
          )),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, style: const TextStyle(
              fontSize: 12, color: MawaddaPalette.muted, height: 1.5,
            )),
          ],
        ],
      )),
      if (trailing != null) trailing!,
    ]),
  );
}

class AvatarView extends StatelessWidget {
  const AvatarView({super.key, this.url, this.size = 52, this.name});
  final String? url;
  final double size;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final hasUrl = url != null && url!.trim().isNotEmpty;
    return Container(
      width: size, height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [MawaddaPalette.gold, Color(0xFFE9DDBD), MawaddaPalette.emeraldLight],
        ),
        boxShadow: [
          BoxShadow(color: MawaddaPalette.emerald.withValues(alpha: .10),
            blurRadius: 9, offset: const Offset(0, 3)),
        ],
      ),
      child: Container(
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
        padding: const EdgeInsets.all(2),
        child: ClipOval(
          child: hasUrl
            ? Image.network(url!, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallback())
            : _fallback(),
        ),
      ),
    );
  }

  Widget _fallback() => Container(
    color: const Color(0xFFE9EFE9),
    alignment: Alignment.center,
    child: Text(
      (name?.trim().isNotEmpty ?? false) ? name!.trim().substring(0, 1) : 'م',
      style: TextStyle(fontSize: size * .40, fontWeight: FontWeight.w900,
        color: MawaddaPalette.emerald),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.subtitle, this.action});
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 30),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 88, height: 88,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFFF2EAD7), Color(0xFFE8EFE9)],
            ),
            border: Border.all(color: const Color(0xFFE6D9B9)),
            boxShadow: [BoxShadow(
              color: MawaddaPalette.emerald.withValues(alpha: .07),
              blurRadius: 18, offset: const Offset(0, 7),
            )],
          ),
          child: Icon(icon, size: 38, color: MawaddaPalette.emerald),
        ),
        const SizedBox(height: 20),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(
          fontSize: 18, fontWeight: FontWeight.w900, color: MawaddaPalette.ink,
        )),
        const SizedBox(height: 8),
        Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(
          color: MawaddaPalette.muted, height: 1.7, fontSize: 12,
        )),
        if (action != null) ...[const SizedBox(height: 20), action!],
      ]),
    ),
  );
}
