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
  Map<String, Offset> _resolvedPositions = {};

  @override
  void initState() {
    super.initState();
    _loadPositions();
  }

  @override
  void didUpdateWidget(covariant EntryFloatingActionsOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    // An action (e.g. translation) can disappear while its long press is
    // active; the gesture recognizer is disposed without onLongPressEnd/Cancel,
    // so prune its drag state here to avoid a stale position when it returns.
    final keys = {for (final action in widget.actions) action.positionKey};
    _dragPositions.removeWhere((key, _) => !keys.contains(key));
    if (_dragKey != null && !keys.contains(_dragKey)) {
      _dragKey = null;
      _dragStartGlobal = null;
      _dragStartPosition = null;
    }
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

  /// Resolves a stored or fallback position that avoids already occupied slots
  /// (fixed actions and earlier draggable actions). Among candidates, a
  /// collision-free slot wins; otherwise one that avoids fixed actions and has
  /// the least total overlap is chosen so the fixed pronunciation action stays
  /// tappable even in a short layout.
  Offset _collisionFreePosition(
    Offset preferred,
    int index,
    double maxLeft,
    double maxTop,
    bool isRtl,
    List<Rect> fixedRects,
    List<Rect> occupied,
  ) {
    double overlapArea(Offset p, List<Rect> rects) {
      final rect = Rect.fromLTWH(p.dx, p.dy, _actionExtent, _actionExtent);
      var area = 0.0;
      for (final other in rects) {
        final hit = rect.intersect(other);
        // Four-digit saved fractions can round an edge-to-edge action by a
        // subpixel; ignore such hairline intersections so a valid layout is
        // not rejected on restore.
        if (hit.width > 0.5 && hit.height > 0.5) {
          area += hit.width * hit.height;
        }
      }
      return area;
    }

    final clamped = Offset(
      preferred.dx.clamp(0.0, maxLeft),
      preferred.dy.clamp(0.0, maxTop),
    );
    if (overlapArea(clamped, occupied) == 0) return clamped;

    final base = _defaultPosition(index, maxLeft, maxTop, isRtl);
    final step = _actionExtent + _actionGap;
    final candidates = <Offset>[
      base,
      for (var top = base.dy - step; top >= 0; top -= step)
        Offset(base.dx, top),
      for (var top = base.dy + step; top <= maxTop; top += step)
        Offset(base.dx, top),
      Offset(base.dx, 0),
      Offset(base.dx, maxTop),
    ];
    var best = base;
    var bestScore = (1, double.maxFinite);
    for (final candidate in candidates) {
      final total = overlapArea(candidate, occupied);
      final fixed = overlapArea(candidate, fixedRects);
      final score = (fixed > 0 ? 1 : 0, total);
      if (total == 0) return candidate;
      if (score.$1 < bestScore.$1 ||
          (score.$1 == bestScore.$1 && score.$2 < bestScore.$2)) {
        best = candidate;
        bestScore = score;
      }
    }
    return best;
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
      if (!_overlapsOtherActions(key, clamped)) {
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
        _resolvedPositions = _resolvePositions(maxLeft, maxTop, isRtl);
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
                  _resolvedPositions[widget.actions[i].positionKey]!,
                ),
            ],
          ),
        );
      },
    );
  }

  Offset _clampToBounds(Offset p) => Offset(
    p.dx.clamp(0.0, _currentBounds.dx),
    p.dy.clamp(0.0, _currentBounds.dy),
  );

  /// Resolves every action's position in index order, checking each draggable
  /// action against the slots already taken by fixed actions and earlier
  /// draggable actions. This keeps fallback slots collision-free even after a
  /// resize or a short layout.
  Map<String, Offset> _resolvePositions(
    double maxLeft,
    double maxTop,
    bool isRtl,
  ) {
    final positions = <String, Offset>{};
    final occupied = <Rect>[];
    final fixedRects = <Rect>[];
    // Place fixed actions first so draggable actions always avoid them.
    for (var i = 0; i < widget.actions.length; i++) {
      final action = widget.actions[i];
      if (action.draggable) continue;
      final position = _clampToBounds(
        _defaultPosition(i, maxLeft, maxTop, isRtl),
      );
      positions[action.positionKey] = position;
      final rect = Rect.fromLTWH(
        position.dx,
        position.dy,
        _actionExtent,
        _actionExtent,
      );
      occupied.add(rect);
      fixedRects.add(rect);
    }
    for (var i = 0; i < widget.actions.length; i++) {
      final action = widget.actions[i];
      if (!action.draggable) continue;
      final key = action.positionKey;
      final drag = _dragPositions[key];
      Offset position;
      if (drag != null) {
        // Active dragging may temporarily pass over other actions; release
        // rejects an overlapping drop.
        position = _clampToBounds(drag);
      } else {
        final stored = _positions[key];
        final preferred = stored != null
            ? Offset(stored.dx * maxLeft, stored.dy * maxTop)
            : _defaultPosition(i, maxLeft, maxTop, isRtl);
        position = _collisionFreePosition(
          preferred,
          i,
          maxLeft,
          maxTop,
          isRtl,
          fixedRects,
          occupied,
        );
      }
      positions[key] = position;
      occupied.add(
        Rect.fromLTWH(position.dx, position.dy, _actionExtent, _actionExtent),
      );
    }
    return positions;
  }

  bool _overlapsOtherActions(String key, Offset position) {
    final rect = Rect.fromLTWH(
      position.dx,
      position.dy,
      _actionExtent,
      _actionExtent,
    );
    for (final entry in _resolvedPositions.entries) {
      if (entry.key == key) continue;
      final other = entry.value;
      if (rect.overlaps(
        Rect.fromLTWH(other.dx, other.dy, _actionExtent, _actionExtent),
      )) {
        return true;
      }
    }
    return false;
  }

  Widget _buildAction(
    BuildContext context,
    EntryFloatingActionSpec action,
    Offset position,
  ) {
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
