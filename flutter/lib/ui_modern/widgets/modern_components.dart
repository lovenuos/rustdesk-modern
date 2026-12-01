import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:window_manager/window_manager.dart';

import '../theme/modern_tokens.dart';

class ModernCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool interactive;
  final VoidCallback? onTap;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;

  const ModernCard({
    Key? key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.interactive = false,
    this.onTap,
    this.borderRadius = 12,
    this.backgroundColor,
    this.borderColor,
  }) : super(key: key);

  @override
  State<ModernCard> createState() => _ModernCardState();
}

class _ModernCardState extends State<ModernCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = ModernPalette.resolve(context, ModernUiController.instance.accent.value);
    final bg = widget.backgroundColor ??
        (widget.interactive && _hover ? p.bgHover : p.bgSurface);
    final border = widget.borderColor ??
        (widget.interactive && _hover ? p.accentBorder : p.borderSubtle);

    Widget content = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(color: border, width: 1),
      ),
      child: widget.child,
    );

    if (widget.interactive || widget.onTap != null) {
      content = MouseRegion(
        cursor: widget.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: widget.onTap != null
            ? GestureDetector(onTap: widget.onTap, child: content)
            : content,
      );
    }
    return content;
  }
}

class ModernPrimaryButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  final EdgeInsetsGeometry padding;
  final bool expand;

  const ModernPrimaryButton({
    Key? key,
    required this.label,
    this.icon,
    this.onPressed,
    this.height = 36,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.expand = false,
  }) : super(key: key);

  @override
  State<ModernPrimaryButton> createState() => _ModernPrimaryButtonState();
}

class _ModernPrimaryButtonState extends State<ModernPrimaryButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = ModernPalette.resolve(context, ModernUiController.instance.accent.value);
    final disabled = widget.onPressed == null;
    final bg = disabled
        ? p.pillBg
        : (_hover ? p.accentHover : p.accent);
    final fg = disabled ? p.textMuted : p.accentForeground;

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: widget.height,
          width: widget.expand ? double.infinity : null,
          padding: widget.padding,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 15, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ModernGhostButton extends StatefulWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  final double? width;
  final String? tooltip;
  final EdgeInsetsGeometry padding;

  const ModernGhostButton({
    Key? key,
    this.label,
    this.icon,
    this.onPressed,
    this.height = 36,
    this.width,
    this.tooltip,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
  }) : super(key: key);

  @override
  State<ModernGhostButton> createState() => _ModernGhostButtonState();
}

class _ModernGhostButtonState extends State<ModernGhostButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = ModernPalette.resolve(context, ModernUiController.instance.accent.value);
    final btn = MouseRegion(
      cursor: widget.onPressed != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: widget.height,
          width: widget.width,
          padding: widget.width != null ? EdgeInsets.zero : widget.padding,
          decoration: BoxDecoration(
            color: _hover ? p.bgHover : p.pillBg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: _hover ? p.borderStrong : p.borderSubtle,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null)
                Icon(
                  widget.icon,
                  size: 15,
                  color: _hover ? p.textPrimary : p.textSecondary,
                ),
              if (widget.icon != null && widget.label != null)
                const SizedBox(width: 6),
              if (widget.label != null)
                Text(
                  widget.label!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: _hover ? p.textPrimary : p.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return Tooltip(message: widget.tooltip!, child: btn);
    }
    return btn;
  }
}

class ModernToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const ModernToggle({
    Key? key,
    required this.value,
    required this.onChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final p = ModernPalette.resolve(context, ModernUiController.instance.accent.value);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          width: 36,
          height: 20,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: value ? p.accent : p.pillBg,
            border: Border.all(
              color: value ? p.accent : p.borderStrong,
              width: 1,
            ),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? p.accentForeground : const Color(0xFFFFFFFF),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

IconData modernPlatformIcon(String platform) {
  final lower = platform.toLowerCase();
  if (lower.contains('mac') || lower.contains('darwin') || lower.contains('ios')) {
    return Icons.laptop_mac_rounded;
  }
  if (lower.contains('android')) {
    return Icons.phone_android_rounded;
  }
  if (lower.contains('linux') || lower.contains('ubuntu') || lower.contains('debian')) {
    return Icons.terminal_rounded;
  }
  return Icons.desktop_windows_rounded;
}

class ModernWindowCaptionBar extends StatelessWidget {
  final Widget? leading;
  final Widget? trailing;

  const ModernWindowCaptionBar({
    Key? key,
    this.leading,
    this.trailing,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final p = ModernPalette.resolve(context, ModernUiController.instance.accent.value);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) {
        if (isDesktop) {
          windowManager.startDragging();
        }
      },
      onDoubleTap: () async {
        if (!isDesktop) return;
        if (await windowManager.isMaximized()) {
          await windowManager.unmaximize();
        } else {
          await windowManager.maximize();
        }
      },
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            if (leading != null) leading!,
            const Spacer(),
            if (trailing != null) trailing!,
            if (isDesktop && !isMacOS) ...[
              _CaptionIconBtn(
                icon: Icons.remove_rounded,
                color: p.textSecondary,
                hoverBg: p.pillBg,
                onTap: () => windowManager.minimize(),
              ),
              _CaptionIconBtn(
                icon: Icons.crop_square_rounded,
                size: 14,
                color: p.textSecondary,
                hoverBg: p.pillBg,
                onTap: () async {
                  if (await windowManager.isMaximized()) {
                    await windowManager.unmaximize();
                  } else {
                    await windowManager.maximize();
                  }
                },
              ),
              _CaptionIconBtn(
                icon: Icons.close_rounded,
                color: p.textSecondary,
                hoverColor: Colors.white,
                hoverBg: p.statusDanger,
                onTap: () => windowManager.close(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CaptionIconBtn extends StatefulWidget {
  final IconData icon;
  final double size;
  final Color color;
  final Color? hoverColor;
  final Color hoverBg;
  final VoidCallback onTap;

  const _CaptionIconBtn({
    required this.icon,
    this.size = 16,
    required this.color,
    this.hoverColor,
    required this.hoverBg,
    required this.onTap,
  });

  @override
  State<_CaptionIconBtn> createState() => _CaptionIconBtnState();
}

class _CaptionIconBtnState extends State<_CaptionIconBtn> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          width: 44,
          height: 40,
          color: _hover ? widget.hoverBg : Colors.transparent,
          alignment: Alignment.center,
          child: Icon(
            widget.icon,
            size: widget.size,
            color: _hover ? (widget.hoverColor ?? widget.color) : widget.color,
          ),
        ),
      ),
    );
  }
}
