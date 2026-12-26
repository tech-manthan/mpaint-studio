import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'icon_paths.dart';
import 'theme.dart';
import 'l10n.dart';

/// An icon from the design, drawn in [color] (the text colour by default).
class StudioIcon extends StatelessWidget {
  const StudioIcon(this.name, {super.key, this.size = 22, this.color});
  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? StudioColors.of(context).text;
    final paths = studioIconPaths[name] ?? '';
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" '
      'stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">$paths</svg>',
      width: size,
      height: size,
      theme: SvgTheme(currentColor: c),
    );
  }
}

/// A floating pill over the canvas.
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.children,
    this.vertical = false,
    this.padding = const EdgeInsets.all(4),
    this.radius = 18,
    this.gap = 2,
  });
  final List<Widget> children;
  final bool vertical;
  final EdgeInsets padding;
  final double radius, gap;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: c.bar, borderRadius: BorderRadius.circular(radius), boxShadow: c.shadows),
      child: Padding(
        padding: padding,
        child: Flex(
          direction: vertical ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: children,
        ),
      ),
    );
  }
}

/// A square icon button; selected ones show in the accent colour.
class ToolButton extends StatelessWidget {
  const ToolButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.selected = false,
    this.size = 44,
    this.radius = 14,
    this.iconSize = 22,
    this.color,
    this.child,
    this.dot = false,
  });
  final String icon;
  final String label;
  final VoidCallback? onPressed;
  final bool selected;
  final double size, radius, iconSize;
  final Color? color;

  /// Drawn instead of the icon when set.
  final Widget? child;

  /// A small dot in the corner: "tap again for more".
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final fg = onPressed == null ? c.text2.withValues(alpha: 0.45) : (selected ? c.onAccent : (color ?? c.text));
    return Tooltip(
      message: tr(label),
      child: Semantics(
        button: true,
        selected: selected,
        label: tr(label),
        excludeSemantics: true,
        child: Material(
          color: selected ? c.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: onPressed,
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  child ?? StudioIcon(icon, size: iconSize, color: fg),
                  if (dot)
                    Positioned(
                      right: 7,
                      bottom: 7,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: fg.withValues(alpha: 0.6), shape: BoxShape.circle),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A text button: primary (accent), soft or ghost.
class StudioButton extends StatelessWidget {
  const StudioButton(
    this.text, {
    super.key,
    this.onPressed,
    this.kind = StudioButtonKind.primary,
    this.icon,
    this.height = 44,
    this.padding = 16,
  });
  final String text;
  final VoidCallback? onPressed;
  final StudioButtonKind kind;
  final String? icon;
  final double height, padding;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final (bg, fg) = switch (kind) {
      StudioButtonKind.primary => (c.accent, c.onAccent),
      StudioButtonKind.soft => (c.raise, c.text),
      StudioButtonKind.ghost => (Colors.transparent, c.text),
    };
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onPressed,
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: padding),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              if (icon != null) StudioIcon(icon!, size: 20, color: fg),
              Flexible(
                child: Text(
                  tr(text),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fg, fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum StudioButtonKind { primary, soft, ghost }

/// A panel's title row with a close button.
class SheetHead extends StatelessWidget {
  const SheetHead(this.title, {super.key, this.onClose, this.onBack, this.trailing = const []});
  final String title;
  final VoidCallback? onClose, onBack;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      spacing: 4,
      children: [
        if (onBack != null) ToolButton(icon: 'back', label: tr('Back'), onPressed: onBack, size: 40),
        Expanded(
          child: Text(
            tr(title),
            style: const TextStyle(fontFamily: titleFont, fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
        ...trailing,
        if (onClose != null) ToolButton(icon: 'close', label: tr('Close'), onPressed: onClose, size: 40),
      ],
    ),
  );
}

/// A small heading inside a panel.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Text(
      tr(text.toUpperCase()),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        color: StudioColors.of(context).text2,
      ),
    ),
  );
}

/// Label, slider and value on one line.
class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.text,
    this.onChangeStart,
    this.onChangeEnd,
  });
  final String label;
  final double value, min, max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeStart, onChangeEnd;

  /// What the value reads as; a percentage by default.
  final String? text;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Row(
      children: [
        SizedBox(width: 96, child: Text(tr(label), style: const TextStyle(fontSize: 14))),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
            onChangeStart: onChangeStart,
            onChangeEnd: onChangeEnd,
          ),
        ),
        SizedBox(
          width: 52,
          child: Text(
            tr(text ?? '${((value - min) / (max - min) * 100).round()}%'),
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 13, color: StudioColors.of(context).text2),
          ),
        ),
      ],
    ),
  );
}

/// A row with a title, an optional line under it and a switch.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.label, this.sub, required this.value, required this.onChanged});
  final String label;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  Text(tr(label), style: const TextStyle(fontSize: 15)),
                  if (sub != null)
                    Text(tr(sub!), style: TextStyle(fontSize: 12, color: StudioColors.of(context).text2)),
                ],
              ),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    ),
  );
}

/// Choices side by side, one selected.
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.items, required this.value, required this.onChanged});
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    // Each choice takes the full 48 px height for touch and screen readers;
    // the highlighted part inside it is smaller.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(color: c.raise, borderRadius: BorderRadius.circular(13)),
      child: Row(
        children: [
          for (final (v, label) in items)
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                selected: v == value,
                label: tr(label),
                onTap: () => onChanged(v),
                child: ExcludeSemantics(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(v),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
                      child: Material(
                        color: v == value ? c.sheet : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          height: 42,
                          child: Center(
                            child: Text(
                              tr(label),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: v == value ? c.text : c.text2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
