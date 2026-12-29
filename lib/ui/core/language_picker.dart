import "package:ciyue/services/translation.dart";
import "package:ciyue/ui/core/language_names.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";

class LanguagePicker extends StatefulWidget {
  const LanguagePicker({
    super.key,
    required this.selectedLanguage,
    required this.onLanguageSelected,
    required this.isSource,
    this.extraLanguages = const {},
  });

  final String selectedLanguage;
  final ValueChanged<String> onLanguageSelected;
  final bool isSource;
  final Map<String, String> extraLanguages;

  @override
  State<LanguagePicker> createState() => _LanguagePickerState();
}

class _LanguagePickerState extends State<LanguagePicker> {
  late final TextEditingController _searchController;
  late List<String> _filteredLanguages;

  Map<String, String> get languages => {
    ...languageMap,
    ...widget.extraLanguages,
  };
  String label(String code, AppLocalizations l) =>
      widget.extraLanguages[code] ?? localizedLanguageName(code, l);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _filteredLanguages = languages.keys.toList();
    if (!widget.isSource) {
      _filteredLanguages.remove("auto");
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterLanguages(String query) {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      final needle = query.toLowerCase();
      _filteredLanguages = languages.keys.where((code) {
        final name = label(code, l10n).toLowerCase();
        return name.contains(needle) ||
            (languages[code] ?? "").toLowerCase().contains(needle) ||
            code.toLowerCase().contains(needle);
      }).toList();
      if (!widget.isSource) {
        _filteredLanguages.remove("auto");
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Column(
      children: [
        const SizedBox(height: 12),
        Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            children: [
              Text(
                l10n.searchLanguage,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
          child: TextField(
            controller: _searchController,
            onChanged: _filterLanguages,
            decoration: InputDecoration(
              hintText: l10n.search,
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: _filteredLanguages.length,
            separatorBuilder: (context, index) => const SizedBox(height: 2),
            itemBuilder: (context, index) {
              final code = _filteredLanguages[index];
              final isSelected = code == widget.selectedLanguage;
              final displayName = label(code, l10n);

              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                selected: isSelected,
                selectedTileColor: theme.colorScheme.primaryContainer
                    .withValues(alpha: 0.4),
                title: Text(
                  displayName,
                  style: TextStyle(
                    fontWeight: isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                    color: isSelected ? theme.colorScheme.primary : null,
                  ),
                ),
                trailing: isSelected
                    ? Icon(
                        Icons.check_circle_rounded,
                        color: theme.colorScheme.primary,
                        size: 20,
                      )
                    : null,
                onTap: () => widget.onLanguageSelected(code),
              );
            },
          ),
        ),
      ],
    );
  }
}
