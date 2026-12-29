import 'package:flutter/material.dart';

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, required this.title, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Color(0xFF182A20))),
            if (subtitle != null) ...[
              const SizedBox(height: 3),
              Text(subtitle!, style: const TextStyle(fontSize: 12, color: Color(0xFF7C8B82))),
            ],
          ])),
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
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFE8F0EA),
        border: Border.all(color: const Color(0xFFD6E2D9), width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasUrl
          ? Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _fallback())
          : _fallback(),
    );
  }

  Widget _fallback() => Center(
        child: Text(
          (name?.trim().isNotEmpty ?? false) ? name!.trim().substring(0, 1) : 'م',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0F5132)),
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
              width: 82,
              height: 82,
              decoration: const BoxDecoration(color: Color(0xFFE8F0EA), shape: BoxShape.circle),
              child: Icon(icon, size: 38, color: const Color(0xFF0F5132)),
            ),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF748178), height: 1.6)),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ]),
        ),
      );
}
