import "package:ciyue/repositories/settings.dart" show EntryDirection;
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";

/// Width reserved for the dictionary-group button beside the back button on a
/// phone-sized entry page.
const double entryLeadingWithGroupWidth = 96.0;

/// The flat text-direction menu button used by wide entry AppBars.
class EntryDirectionMenuButton extends StatelessWidget {
  const EntryDirectionMenuButton({
    super.key,
    required this.direction,
    required this.onSelected,
  });

  final EntryDirection direction;
  final ValueChanged<EntryDirection> onSelected;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context)!;
    return PopupMenuButton<EntryDirection>(
      tooltip: labels.entryDirectionMenu,
      icon: const Icon(Icons.format_textdirection_r_to_l, size: 20),
      initialValue: direction,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final mode in EntryDirection.values)
          PopupMenuItem(
            value: mode,
            child: Text(_directionLabel(labels, mode)),
          ),
      ],
    );
  }
}

/// Narrow-screen overflow for the shared entry AppBar actions.
///
/// Keeps the search field usable by moving the low-frequency actions and the
/// text-direction picker into one menu; wide screens keep the flat buttons.
class EntryOverflowButton extends StatelessWidget {
  const EntryOverflowButton({
    super.key,
    required this.word,
    required this.direction,
    required this.onDirectionSelected,
    this.onReadFromHere,
    this.onChat,
    this.onCopy,
  });

  final String word;
  final EntryDirection direction;
  final ValueChanged<EntryDirection> onDirectionSelected;
  final VoidCallback? onReadFromHere;
  final VoidCallback? onChat;
  final VoidCallback? onCopy;

  static const buttonKey = ValueKey<String>("entryOverflowButton");

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return PopupMenuButton<_EntryOverflowAction>(
      key: buttonKey,
      tooltip: locale.more,
      icon: const Icon(Icons.more_vert, size: 20),
      onSelected: (action) {
        switch (action) {
          case _EntryOverflowAction.readFromHere:
            onReadFromHere?.call();
            break;
          case _EntryOverflowAction.chat:
            onChat?.call();
            break;
          case _EntryOverflowAction.copy:
            onCopy?.call();
            break;
          case _EntryOverflowAction.directionAuto:
            onDirectionSelected(EntryDirection.auto);
            break;
          case _EntryOverflowAction.directionRtl:
            onDirectionSelected(EntryDirection.rtl);
            break;
          case _EntryOverflowAction.directionLtr:
            onDirectionSelected(EntryDirection.ltr);
            break;
        }
      },
      itemBuilder: (context) {
        final items = <PopupMenuEntry<_EntryOverflowAction>>[];
        final actions = <PopupMenuItem<_EntryOverflowAction>>[
          if (onReadFromHere != null)
            _actionItem(
              _EntryOverflowAction.readFromHere,
              Icons.auto_stories_outlined,
              locale.readFromHere,
            ),
          if (onChat != null)
            _actionItem(
              _EntryOverflowAction.chat,
              Icons.chat_bubble_outline,
              locale.askAboutWord(word),
            ),
          if (onCopy != null)
            _actionItem(_EntryOverflowAction.copy, Icons.copy, locale.copy),
        ];
        if (actions.isNotEmpty) {
          items.addAll(actions);
          items.add(const PopupMenuDivider(height: _kOverflowDividerHeight));
        }
        items.add(
          PopupMenuItem<_EntryOverflowAction>(
            enabled: false,
            height: 32,
            child: Text(
              locale.entryDirectionMenu,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        );
        for (final (action, mode) in [
          (_EntryOverflowAction.directionAuto, EntryDirection.auto),
          (_EntryOverflowAction.directionRtl, EntryDirection.rtl),
          (_EntryOverflowAction.directionLtr, EntryDirection.ltr),
        ]) {
          final selected = mode == direction;
          items.add(
            PopupMenuItem<_EntryOverflowAction>(
              value: action,
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: selected ? theme.colorScheme.primary : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_directionLabel(locale, mode))),
                ],
              ),
            ),
          );
        }
        return items;
      },
    );
  }

  PopupMenuItem<_EntryOverflowAction> _actionItem(
    _EntryOverflowAction action,
    IconData icon,
    String label,
  ) {
    return PopupMenuItem<_EntryOverflowAction>(
      value: action,
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
        ],
      ),
    );
  }
}

enum _EntryOverflowAction {
  readFromHere,
  chat,
  copy,
  directionAuto,
  directionRtl,
  directionLtr,
}

const double _kOverflowDividerHeight = 8.0;

String _directionLabel(AppLocalizations labels, EntryDirection mode) =>
    switch (mode) {
      EntryDirection.auto => labels.entryDirectionAuto,
      EntryDirection.rtl => labels.entryDirectionRtl,
      EntryDirection.ltr => labels.entryDirectionLtr,
    };
