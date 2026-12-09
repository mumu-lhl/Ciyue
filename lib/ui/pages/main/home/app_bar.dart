import "package:ciyue/core/providers.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/utils.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "drawer.dart";
import "more_button.dart";
import "search.dart";

String _localizedGroupName(BuildContext context, String name) =>
    name == "Default" ? AppLocalizations.of(context)!.default_ : name;

/// The display name of the current dictionary group, or null while the group
/// list is still loading.
String? _currentGroupName(BuildContext context, int groupId) {
  if (dictManager.groups.isEmpty) return null;
  final group = dictManager.groups.firstWhere(
    (group) => group.id == groupId,
    orElse: () => dictManager.groups.first,
  );
  return _localizedGroupName(context, group.name);
}

/// Measures a single-line group name with the same style and text scale as
/// the label, capped so long names still ellipsize.
double _measureGroupNameWidth(
  BuildContext context,
  String name,
  double maxWidth,
) {
  final painter = TextPainter(
    text: TextSpan(text: name, style: Theme.of(context).textTheme.bodyMedium),
    maxLines: 1,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: maxWidth);
  final width = painter.width;
  painter.dispose();
  return width;
}

class HomeAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const HomeAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final model = ref.watch(historyModelProvider);
    final dictManagerModel = ref.watch(dictManagerModelProvider);
    final showGroupName = ref.watch(
      settingsProvider.select((settings) => settings.showGroupNameInAppBar),
    );

    if (model.isSelecting) {
      return AppBar(
        title: Text(
          AppLocalizations.of(context)!.nSelected(model.selectedIds.length),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            model.clearSelection();
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.select_all),
            onPressed: () => model.selectAll(),
          ),
          IconButton(
            icon: const Icon(Icons.book_outlined),
            onPressed: () async {
              await model.addSelectedToWordbook(
                ref.read(wordbookModelProvider),
              );
              ref.read(wordbookModelProvider).updateWordList();
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => model.deleteSelected(),
          ),
        ],
      );
    } else {
      final screenWidth = MediaQuery.sizeOf(context).width;
      final isDesktop = screenWidth >= 600.0;
      // In the split view the word tab bar owns the group switcher and the
      // home options. Compact layouts have no tab bar and keep both here.
      // A portrait large-screen tablet counts as "desktop" by width but keeps
      // the compact layout (useDesktopLayout also requires landscape), so the
      // search box must follow the same layout decision the body uses.
      final inSplitView = useDesktopLayout(context);
      final searchBar = (settings.searchBarInAppBar && !inSplitView)
          ? const HomeSearchBar()
          : null;
      final currentGroupName = _currentGroupName(
        context,
        dictManagerModel.groupId,
      );
      // The app bar has 48px per action button, a 16px gap between the
      // leading slot and the title, and the search bar needs about 140px for
      // its own controls. Give the group name what is left, and skip it when
      // that is too narrow to read.
      const baseLeadingWidth = 56.0;
      const actionWidth = 48.0;
      const minSearchBarWidth = 140.0;
      const titleSpacing = 16.0;
      final actionsWidth =
          actionWidth +
          (settings.showMoreOptionsButton && !inSplitView ? actionWidth : 0.0);
      final groupNameMaxWidth = searchBar != null
          ? (screenWidth -
                    baseLeadingWidth -
                    actionsWidth -
                    minSearchBarWidth -
                    titleSpacing)
                .clamp(0.0, 120.0)
                .toDouble()
          : 120.0;
      final groupNameWidth = currentGroupName == null
          ? 0.0
          : _measureGroupNameWidth(
              context,
              currentGroupName,
              groupNameMaxWidth,
            );
      final showGroupNameInLeading =
          settings.showSidebarIcon &&
          !isDesktop &&
          showGroupName &&
          currentGroupName != null &&
          groupNameMaxWidth >= 32.0 &&
          groupNameWidth > 0.0;

      return AppBar(
        title: searchBar,
        leadingWidth: showGroupNameInLeading
            ? baseLeadingWidth + groupNameWidth
            : null,
        // Use the same book icon as the word-page group switchers instead of
        // the generic drawer lines.
        leading: settings.showSidebarIcon && !isDesktop
            ? Builder(
                builder: (context) {
                  final locale = AppLocalizations.of(context)!;
                  return IconButton(
                    icon: showGroupNameInLeading
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.collections_bookmark_outlined),
                              const SizedBox(width: 4),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: groupNameMaxWidth,
                                ),
                                child: Text(
                                  currentGroupName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          )
                        : const Icon(Icons.collections_bookmark_outlined),
                    tooltip: showGroupNameInLeading
                        ? "${locale.dictionaryGroups}: $currentGroupName"
                        : locale.dictionaryGroups,
                    // The e-ink mode shows the same list in a zero-length
                    // overlay: the drawer's slide would leave a smear.
                    onPressed: () => settings.eInkMode
                        ? showGroupDrawer(context)
                        : Scaffold.of(context).openDrawer(),
                  );
                },
              )
            : null,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: AppLocalizations.of(context)!.aiChat,
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: () => context.push("/chat"),
          ),
          // On mobile the drawer already hosts the dictionary-group
          // list; a second switcher here (icon + group name +
          // dropdown arrow) eats a wide slice of the search row.
          if (isDesktop && settings.showSidebarIcon && !inSplitView)
            const GroupSelectorButton(),
          if (settings.showMoreOptionsButton && !inSplitView)
            const MoreButton(),
        ],
      );
    }
  }
}

class GroupSelectorButton extends ConsumerWidget {
  /// When true only the icon is drawn; the current group name stays in the
  /// tooltip. Used on phone-sized word pages where the AppBar is already full.
  final bool compact;

  const GroupSelectorButton({super.key, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dictManagerModel = ref.watch(dictManagerModelProvider);
    final groupId = dictManagerModel.groupId;
    final isSwitchingGroup = dictManagerModel.isSwitchingGroup;

    // A word page can be opened before the group list finishes loading; hide
    // the switcher until there is something to switch to.
    final groupName = _currentGroupName(context, groupId);
    if (groupName == null) {
      return const SizedBox.shrink();
    }

    return PopupMenuButton<int>(
      tooltip: compact
          ? "${AppLocalizations.of(context)!.dictionaryGroups}: $groupName"
          : AppLocalizations.of(context)!.dictionaryGroups,
      icon: compact
          ? const Icon(Icons.collections_bookmark_outlined, size: 20)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.collections_bookmark_outlined, size: 20),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Text(
                    groupName,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const Icon(Icons.arrow_drop_down, size: 18),
              ],
            ),
      enabled: !isSwitchingGroup,
      onSelected: (int selectedGroupId) async {
        if (selectedGroupId != groupId) {
          await ref
              .read(dictManagerModelProvider)
              .setCurrentGroup(selectedGroupId);
        }
      },
      itemBuilder: (context) => [
        for (final group in dictManager.groups)
          PopupMenuItem<int>(
            value: group.id,
            child: Row(
              children: [
                Icon(
                  group.id == groupId
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: group.id == groupId
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(_localizedGroupName(context, group.name))),
              ],
            ),
          ),
      ],
    );
  }
}
