import 'dart:math' as math;

import 'package:fl_clash/ui/context.dart';
import 'package:fl_clash/ui/focus.dart';
import 'package:fl_clash/ui/frosted_surface.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/liquid_glass.dart';
import 'package:fl_clash/ui/measure.dart';
import 'package:fl_clash/ui/metrics.dart';
import 'package:fl_clash/ui/shape.dart';
import 'package:fl_clash/ui/surface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'fade_box.dart';
import 'scaffold.dart';
import 'text.dart';
import 'title_badge.dart';

class Info {
  final String label;
  final Glyph? glyph;

  const Info({required this.label, this.glyph});
}

class InfoHeader extends StatelessWidget {
  final Info info;
  final List<Widget> actions;
  final EdgeInsets? padding;
  final double? space;

  const InfoHeader({
    super.key,
    required this.info,
    this.padding,
    this.space,
    List<Widget>? actions,
  }) : actions = actions ?? const [];

  @override
  Widget build(BuildContext context) {
    final actionInset = 8.mAp(context);
    EdgeInsetsGeometry nextPadding = (padding ?? baseInfoEdgeInsetsOf(context));
    if (actions.isNotEmpty) {
      nextPadding = nextPadding.subtract(
        EdgeInsets.symmetric(vertical: actionInset),
      );
    }
    final lineHeight = MeasureScope.of(context).cardHeaderHeight;
    final rowHeight = info.glyph == null
        ? lineHeight
        : math.max(lineHeight, IconTheme.of(context).size ?? Glyph.size);
    return Padding(
      padding: nextPadding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            flex: 1,
            child: Row(
              mainAxisSize: MainAxisSize.max,
              children: [
                if (info.glyph case final glyph?) ...[
                  GlyphIcon(
                    glyph,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                ],
                Flexible(
                  flex: 1,
                  child: TitleBadge.wrap(
                    context,
                    TooltipText(
                      text: Text(
                        info.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.cardHeaderStyle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (actions.isNotEmpty)
            SizedBox(
              height: rowHeight + actionInset * 2,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: space ?? appBarActionSpace,
                children: [...actions],
              ),
            ),
        ],
      ),
    );
  }
}

const commonCardIconSize = 20.0;

const _selectionOutline = 1.0;

class CommonCard extends StatelessWidget {
  const CommonCard({
    super.key,
    bool? isSelected,
    this.onPressed,
    this.radius,
    this.padding,
    this.enterAnimated = false,
    this.shape,
    this.isError = false,
    this.enterActionsOnRight = false,
    this.statesController,
    this.inert = false,
    this.fillsSelection = false,
    this.outlinesSelection = false,
    this.frosts = true,
    required this.child,
  }) : isSelected = isSelected ?? false;

  /// False for a group's row: panes side by side would part into tiles.
  final bool frosts;

  /// Ignores presses in the enabled colors, so toggling it animates nothing.
  final bool inert;
  final bool enterAnimated;
  final bool enterActionsOnRight;

  /// A selected card keeps its fill unless [fillsSelection]; callers mark it.
  final bool isSelected;
  final bool fillsSelection;
  final bool outlinesSelection;
  final bool isError;
  final void Function()? onPressed;
  final Widget child;
  final EdgeInsets? padding;
  final double? radius;
  final OutlinedBorder? shape;
  final WidgetStatesController? statesController;

  BorderSide _buildBorderSide(
    BuildContext context,
    Set<WidgetState> states, {
    required bool ringed,
  }) {
    final colorScheme = context.colorScheme;
    if (ringed && states.contains(WidgetState.focused)) {
      final side = focusRingSide(colorScheme);
      return isError ? side.copyWith(color: colorScheme.error) : side;
    }
    if (isSelected && outlinesSelection) {
      return BorderSide(color: colorScheme.primary, width: _selectionOutline);
    }
    return BorderSide.none;
  }

  bool get _filled => isSelected && fillsSelection;

  Color _buildBackgroundColor(BuildContext context, SurfaceLevel level) {
    final colorScheme = context.colorScheme;
    if (isError) {
      return colorScheme.errorContainer;
    }
    if (_filled) {
      return colorScheme.primary;
    }
    return level.colorOf(colorScheme);
  }

  Color _buildForegroundColor(BuildContext context) {
    final colorScheme = context.colorScheme;
    if (isError) {
      return colorScheme.onErrorContainer;
    }
    if (_filled) {
      return colorScheme.onPrimary;
    }
    return colorScheme.onSurfaceVariant;
  }

  Color _buildIconColor(BuildContext context) {
    final colorScheme = context.colorScheme;
    if (isError) {
      return colorScheme.onErrorContainer;
    }
    if (_filled) {
      return colorScheme.onPrimary;
    }
    return colorScheme.primary;
  }

  /// On glass a card frosts, or over a frost fills; error and fill stay solid.
  ({Color fill, ButtonLayerBuilder? builder}) _buildGlassBackground(
    BuildContext context,
    Color background,
    OutlinedBorder shape,
  ) {
    if (!LiquidGlassScope.of(context) || isError || _filled) {
      return (fill: background, builder: null);
    }
    if (FrostScope.maybeOf(context) case final frost?) {
      return (fill: frost.fillOf(background), builder: null);
    }
    final quality = LiquidGlassScope.qualityOf(context);
    if (!frosts) {
      final opacity = LiquidGlassStyle.frostOpacity(quality);
      return (
        fill: background.withValues(alpha: background.a * opacity),
        builder: null,
      );
    }
    if (shape is! RoundedSuperellipseBorder) {
      return (fill: background, builder: null);
    }
    final corners = shape.borderRadius.resolve(Directionality.of(context));
    return (
      fill: Colors.transparent,
      builder: (context, states, child) => LiquidGlass(
        style: LiquidGlassStyle.frost(background, quality),
        borderRadius: corners,
        pressed: states.contains(WidgetState.pressed),
        child: FrostScope(
          surface: background,
          opacity: LiquidGlassStyle.frostOpacity(quality),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }

  Widget _buildButton(BuildContext context, SurfaceLevel level) {
    final iconColor = _buildIconColor(context);
    final foregroundColor = _buildForegroundColor(context);
    final remote = RemoteFocusAdapter.isEnabledOf(context);
    final shape = this.shape ?? AppShape.all(radius ?? AppCorner.md);
    final glass = _buildGlassBackground(
      context,
      _buildBackgroundColor(context, level),
      shape,
    );
    return ValueListenableBuilder(
      valueListenable: FocusMovedByKey.instance,
      builder: (context, movedByKey, content) => FilledButton(
        statesController: statesController,
        clipBehavior: Clip.antiAlias,
        style:
            FilledButton.styleFrom(
              padding: padding ?? EdgeInsets.zero,
              shape: shape,
              iconSize: commonCardIconSize,
              iconColor: iconColor,
              foregroundColor: foregroundColor,
              disabledIconColor: inert ? iconColor : null,
              disabledForegroundColor: inert ? foregroundColor : null,
              elevation: 0,
            ).copyWith(
              backgroundColor: WidgetStatePropertyAll(glass.fill),
              backgroundBuilder: switch (glass.builder) {
                // The button strokes its side under the pane, which frosts it.
                final pane? => (context, states, child) => _StrokeOver(
                  shape: shape,
                  side: _buildBorderSide(
                    context,
                    states,
                    ringed: remote || movedByKey,
                  ),
                  child: pane(context, states, child),
                ),
                null => null,
              },
              side: WidgetStateProperty.resolveWith(
                (states) => _buildBorderSide(
                  context,
                  states,
                  ringed: remote || movedByKey,
                ),
              ),
            ),
        onPressed: inert ? null : onPressed,
        child: content,
      ),
      child: Semantics(
        selected: isSelected ? true : null,
        child: SurfaceScope(level: level, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final button = _buildButton(context, context.raisedSurfaceLevel);
    final card = !enterActionsOnRight
        ? button
        : Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (event is! KeyDownEvent ||
                  event.logicalKey != LogicalKeyboardKey.arrowRight) {
                return KeyEventResult.ignored;
              }
              final focusNode = FocusManager.instance.primaryFocus;
              final context = focusNode?.context;
              if (focusNode == null || context == null) {
                return KeyEventResult.ignored;
              }
              final action = focusNode.descendants
                  .where((node) => node.skipTraversal && node.canRequestFocus)
                  .firstOrNull;
              if (action != null) {
                action.requestFocus();
                return KeyEventResult.handled;
              }
              if (focusNode.skipTraversal ||
                  context.findAncestorWidgetOfExactType<IconButton>() != null) {
                return KeyEventResult.ignored;
              }
              return focusNode.nextFocus()
                  ? KeyEventResult.handled
                  : KeyEventResult.ignored;
            },
            child: button,
          );

    return switch (enterAnimated) {
      true => FadeScaleEnterBox(child: card),
      false => card,
    };
  }
}

/// A focus node left out of the traversal that walks between cards: a card
/// that must not be a stop, or an action inside a card reached by arrow right.
class SkipTraversalFocusNode extends FocusNode {
  @override
  bool get skipTraversal => true;
}

class _StrokeOver extends StatelessWidget {
  const _StrokeOver({
    required this.shape,
    required this.side,
    required this.child,
  });

  final OutlinedBorder shape;
  final BorderSide side;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (side == BorderSide.none) {
      return child;
    }
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: ShapeDecoration(shape: shape.copyWith(side: side)),
      child: child,
    );
  }
}
