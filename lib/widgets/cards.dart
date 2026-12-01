// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme.dart';

/// 테두리만 있는 동그라미 안의 아이콘 (시안의 카드 왼쪽 아이콘).
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.size = 44, this.color});
  final IconData icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: context.palette.border),
    ),
    child: Icon(icon, size: size * 0.46, color: color ?? context.palette.ink),
  );
}

/// 둥근 카드 한 줄: 왼쪽 아이콘 동그라미, 제목·설명, 오른쪽 꺾쇠(또는 [trailing]).
class ListCard extends StatelessWidget {
  const ListCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor,
    this.margin = EdgeInsets.zero,
  });

  /// 카드 바깥 여백 (목록에서 카드 사이 간격).
  final EdgeInsets margin;
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: margin,
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              children: [
                IconBadge(icon, color: iconColor),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle!,
                          style: TextStyle(fontSize: 13, color: p.muted),
                        ),
                      ],
                    ],
                  ),
                ),
                trailing ??
                    (onTap == null
                        ? const SizedBox(width: 8)
                        : Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              color: p.muted,
                            ),
                          )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
