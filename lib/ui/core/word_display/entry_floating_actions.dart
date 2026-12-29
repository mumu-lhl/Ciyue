import "dart:async";
import "dart:math" as math;

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/ui/core/word_display/buttons.dart";
import "package:ciyue/ui/core/word_display/entry_actions.dart";
import "package:ciyue/ui/core/word_display/entry_translation.dart";
import "package:flutter/services.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:material_ui/material_ui.dart";

/// Preference key for the bookmark button's normalized floating position.
const String entryFloatingStarPositionKey = "entryFloatingStarPosition";

/// Preference key for the entry-translation button's floating position.
const String entryFloatingTranslatePositionKey =
    "entryFloatingTranslatePosition";

/// Preference keys for the AI refresh/edit fallback on hosts without a bar.
const String entryFloatingAiRefreshPositionKey =
    "entryFloatingAiRefreshPosition";
const String entryFloatingAiEditPositionKey = "entryFloatingAiEditPosition";

/// Preference key for the pronunciation fallback on hosts without a bar.
const String entryFloatingPronouncePositionKey =
    "entryFloatingPronouncePosition";

const double _actionExtent = 48.0;
const double _actionGap = 8.0;

/// One action rendered by [EntryFloatingActionsOverlay].
class EntryFloatingActionSpec {
  const EntryFloatingActionSpec({
    required this.positionKey,
    required this.builder,
    this.draggable = true,
  });

  /// Preference key storing this action's normalized `x,y` top-left position.
  final String positionKey;

  /// Builds the button itself.
  final WidgetBuilder builder;

  /// Whether a long press moves this action. Non-draggable actions keep their
  /// stacked slot and retain their own long-press gesture (pronunciation).
  final bool draggable;
}

/// Lays [actions] over [child] and lets each one be moved by a long press.
///
/// Positions are stored as fractions of the movable range so they survive
/// rotation and window resizing; a missing or invalid value falls back to the
/// bottom trailing corner. Movement is immediate (no animation), which keeps
/// dragging workable in e-ink mode.
class EntryFloatingActionsOverlay extends StatefulWidget {
  const EntryFloatingActionsOverlay({
    super.key,
    required this.child,
    required this.actions,
    this.bottomInset = 0.0,
  });

  final Widget child;
  final List<EntryFloatingActionSpec> actions;

  /// Space at the bottom reserved for a bottom dictionary tab bar, so
  /// default and dragged positions never cover or intercept it.
  final double bottomInset;

  @override
  State<EntryFloatingActionsOverlay> createState() =>
      _EntryFloatingActionsOverlayState();
}

/// Adds the draggable entry action buttons over [child] when [enabled] is
/// true. The translation button only appears while one of [dictIds] has a
/// WebView entry translation target.
///
/// Hosts without a bottom action bar ([hasBottomBar] == false) get a floating
/// overflow menu in [EntrySecondaryActionsPlacement.overflow] placement and
/// floating AI refresh/edit actions while the AI panel is open, so those
/// entries keep the actions a bottom bar would otherwise provide.
class EntryFloatingActionsLayer extends StatelessWidget {
  const EntryFloatingActionsLayer({
    super.key,
    required this.enabled,
    required this.word,
    required this.child,
    this.dictIds = const [],
    this.bottomInset = 0.0,
    this.hasBottomBar = true,
  });

  final bool enabled;
  final String word;
  final Widget child;

  /// Candidate dictionaries of the entry on screen, in priority order, used to
  /// scope translation to the displayed entry rather than any active WebView on
  /// the route. The first candidate with a registered translation target wins;
  /// an expanded-panel host can pass all expanded dictionaries so a native
  /// StarDict panel does not hide a visible WebView panel's translation.
  final List<int> dictIds;

  /// Reserved bottom space (e.g. bottom dictionary tabs).
  final double bottomInset;

  /// False when the host supplies no bottom action bar, such as the phone
  /// word-list pager.
  final bool hasBottomBar;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return ValueListenableBuilder(
      valueListenable: entryTranslationRevision,
      builder: (context, _, _) {
        InAppWebViewController? controller;
        for (final dictId in dictIds) {
          controller = entryTranslationControllerFor(dictId);
          if (controller != null) break;
        }
        final placement = settings.entrySecondaryActionsPlacement;
        final barLess = !hasBottomBar;
        return ValueListenableBuilder(
          valueListenable: entryAIActionsVisible,
          builder: (context, aiVisible, _) {
            final actions = <EntryFloatingActionSpec>[];
            EntryFloatingActionSpec pronounceSpec() => EntryFloatingActionSpec(
              positionKey: entryFloatingPronouncePositionKey,
              draggable: false,
              builder: (_) =>
                  WordPronounceIconButton(word: word, floating: true),
            );
            if (placement == EntrySecondaryActionsPlacement.overflow) {
              // With a bottom bar the overflow menu lives in the bar; only
              // bar-less hosts need a floating overflow button.
              if (barLess) {
                actions.add(
                  EntryFloatingActionSpec(
                    positionKey: entryFloatingStarPositionKey,
                    builder: (_) => WordEntryOverflowFloatingButton(
                      word: word,
                      showTranslate: controller != null,
                      showAIActions: aiVisible,
                      translationController: controller,
                    ),
                  ),
                );
                actions.add(pronounceSpec());
              }
            } else {
              actions.add(
                EntryFloatingActionSpec(
                  positionKey: entryFloatingStarPositionKey,
                  builder: (_) => WordStarFloatingButton(word: word),
                ),
              );
              // A bar-less host has no bottom bar pronunciation button.
              if (barLess) {
                actions.add(pronounceSpec());
              }
              if (controller != null) {
                actions.add(
                  EntryFloatingActionSpec(
                    positionKey: entryFloatingTranslatePositionKey,
                    builder: (_) =>
                        WordTranslateFloatingButton(controller: controller),
                  ),
                );
              }
              if (barLess && aiVisible) {
                actions.add(
                  EntryFloatingActionSpec(
                    positionKey: entryFloatingAiRefreshPositionKey,
                    builder: (_) => WordAIRefreshFloatingButton(word: word),
                  ),
                );
                actions.add(
                  EntryFloatingActionSpec(
                    positionKey: entryFloatingAiEditPositionKey,
                    builder: (_) => WordAIEditFloatingButton(word: word),
                  ),
                );
              }
            }
            if (actions.isEmpty) return child;
            return EntryFloatingActionsOverlay(
              actions: actions,
              bottomInset: bottomInset,
              child: child,
            );
          },
        );
      },
    );
  }
}

class _EntryFloatingActionsOverlayState
    extends State<EntryFloatingActionsOverlay> {
  final Map<String, Offset> _positions = {};
  final Map<String, Offset> _dragPositions = {};
  String? _dragKey;
  Offset? _dragStartGlobal;
  Offset? _dragStartPosition;
  Offset _currentBounds = Offset.zero;
  bool _isRtl = false;

  @override
  void initState() {
    super.initState();
    _loadPositions();
  }

  @override
  void didUpdateWidget(covariant EntryFloatingActionsOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadPositions();
  }

  void _loadPositions() {
    for (final action in widget.actions) {
      if (_positions.containsKey(action.positionKey)) continue;
      final parsed = _parsePosition(prefs.getString(action.positionKey));
      if (parsed != null) _positions[action.positionKey] = parsed;
    }
  }

  static Offset? _parsePosition(String? raw) {
    if (raw == null) return null;
    final parts = raw.split(",");
    if (parts.length != 2) return null;
    final x = double.tryParse(parts[0]);
    final y = double.tryParse(parts[1]);
    if (x == null || y == null || !x.isFinite || !y.isFinite) return null;
    return Offset(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
  }

  Offset _defaultPosition(
    int index,
    double maxLeft,
    double maxTop,
    bool isRtl,
  ) {
    final margin = kFloatingActionButtonMargin;
    final left = isRtl
        ? margin.clamp(0.0, maxLeft)
        : (maxLeft - margin).clamp(0.0, maxLeft);
    final top = (maxTop - margin - index * (_actionExtent + _actionGap)).clamp(
      0.0,
      maxTop,
    );
    return Offset(left, top);
  }

  void _startDrag(String key, LongPressStartDetails details, Offset current) {
    unawaited(HapticFeedback.mediumImpact());
    setState(() {
      _dragKey = key;
      _dragStartGlobal = details.globalPosition;
      _dragStartPosition = current;
      _dragPositions[key] = current;
    });
  }

  void _moveDrag(LongPressMoveUpdateDetails details) {
    final key = _dragKey;
    final startGlobal = _dragStartGlobal;
    final startPosition = _dragStartPosition;
    if (key == null || startGlobal == null || startPosition == null) return;
    final delta = details.globalPosition - startGlobal;
    final bounds = _currentBounds;
    final next = Offset(
      (startPosition.dx + delta.dx).clamp(0.0, bounds.dx),
      (startPosition.dy + delta.dy).clamp(0.0, bounds.dy),
    );
    setState(() => _dragPositions[key] = next);
  }

  /// Whether [position] would cover a non-draggable action, which keeps its
  /// stacked slot and must stay tappable.
  bool _overlapsFixedAction(String key, Offset position) {
    final rect = Rect.fromLTWH(
      position.dx,
      position.dy,
      _actionExtent,
      _actionExtent,
    );
    for (var i = 0; i < widget.actions.length; i++) {
      final action = widget.actions[i];
      if (action.draggable || action.positionKey == key) continue;
      final fixed = _defaultPosition(
        i,
        _currentBounds.dx,
        _currentBounds.dy,
        _isRtl,
      );
      if (rect.overlaps(
        Rect.fromLTWH(fixed.dx, fixed.dy, _actionExtent, _actionExtent),
      )) {
        return true;
      }
    }
    return false;
  }

  void _endDrag() {
    final key = _dragKey;
    if (key == null) return;
    final position = _dragPositions[key];
    final bounds = _currentBounds;
    if (position != null) {
      final clamped = Offset(
        position.dx.clamp(0.0, bounds.dx),
        position.dy.clamp(0.0, bounds.dy),
      );
      if (!_overlapsFixedAction(key, clamped)) {
        final fraction = Offset(
          bounds.dx <= 0 ? 0 : (clamped.dx / bounds.dx).clamp(0.0, 1.0),
          bounds.dy <= 0 ? 0 : (clamped.dy / bounds.dy).clamp(0.0, 1.0),
        );
        _positions[key] = fraction;
        unawaited(
          prefs
              .setString(
                key,
                "${fraction.dx.toStringAsFixed(4)},"
                "${fraction.dy.toStringAsFixed(4)}",
              )
              .then<void>(
                (_) {},
                onError: (Object error, StackTrace stack) {
                  talker.warning(
                    "Failed to save floating action position for $key: $error",
                  );
                },
              ),
        );
      }
    }
    setState(() {
      _dragKey = null;
      _dragStartGlobal = null;
      _dragStartPosition = null;
      _dragPositions.remove(key);
    });
  }

  void _cancelDrag() {
    final key = _dragKey;
    if (key == null) return;
    setState(() {
      _dragKey = null;
      _dragStartGlobal = null;
      _dragStartPosition = null;
      _dragPositions.remove(key);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.actions.isEmpty) return widget.child;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (!size.width.isFinite || !size.height.isFinite) {
          return widget.child;
        }
        final maxLeft = math.max(0.0, size.width - _actionExtent);
        final maxTop = math.max(
          0.0,
          size.height - widget.bottomInset - _actionExtent,
        );
        _currentBounds = Offset(maxLeft, maxTop);
        _isRtl = isRtl;
        return SizedBox(
          width: size.width,
          height: size.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              widget.child,
              for (var i = 0; i < widget.actions.length; i++)
                _buildAction(
                  context,
                  widget.actions[i],
                  i,
                  maxLeft,
                  maxTop,
                  isRtl,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAction(
    BuildContext context,
    EntryFloatingActionSpec action,
    int index,
    double maxLeft,
    double maxTop,
    bool isRtl,
  ) {
    final dragging = action.draggable
        ? _dragPositions[action.positionKey]
        : null;
    final stored = action.draggable ? _positions[action.positionKey] : null;
    Offset raw;
    if (dragging != null) {
      // Active dragging may temporarily pass over other actions; release
      // rejects an overlap with a fixed action.
      raw = dragging;
    } else if (stored != null &&
        !_overlapsFixedAction(
          action.positionKey,
          Offset(stored.dx * maxLeft, stored.dy * maxTop),
        )) {
      raw = Offset(stored.dx * maxLeft, stored.dy * maxTop);
    } else {
      raw = _defaultPosition(index, maxLeft, maxTop, isRtl);
    }
    final position = Offset(
      raw.dx.clamp(0.0, maxLeft),
      raw.dy.clamp(0.0, maxTop),
    );
    if (!action.draggable) {
      return Positioned(
        left: position.dx,
        top: position.dy,
        child: SizedBox(
          key: ValueKey("entryFloatingAction_${action.positionKey}"),
          width: _actionExtent,
          height: _actionExtent,
          child: Center(child: action.builder(context)),
        ),
      );
    }
    return Positioned(
      left: position.dx,
      top: position.dy,
      child: GestureDetector(
        key: ValueKey("entryFloatingAction_${action.positionKey}"),
        behavior: HitTestBehavior.opaque,
        onLongPressStart: (details) =>
            _startDrag(action.positionKey, details, position),
        onLongPressMoveUpdate: _moveDrag,
        onLongPressEnd: (_) => _endDrag(),
        onLongPressCancel: _cancelDrag,
        child: SizedBox(
          width: _actionExtent,
          height: _actionExtent,
          child: Center(child: action.builder(context)),
        ),
      ),
    );
  }
}
