import "dart:async";

import "package:ciyue/ui/pages/translate/proton_controls.dart";

import "package:ciyue/services/bergamot/pack_panel.dart";
import "package:ciyue/services/offline_translator.dart" show OfflineSetup;
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/adaptive_segmented_button.dart";
import "package:ciyue/ui/core/app_dropdown.dart";
import "package:ciyue/ui/core/language_names.dart";
import "package:ciyue/ui/core/language_picker.dart";
import "package:ciyue/ui/core/word_display/entry_translation_source_panel.dart";
import "package:ciyue/ui/pages/settings/ai_settings/ai_settings_page.dart";
import "package:ciyue/viewModels/translate_settings_view_model.dart";
import "package:material_ui/material_ui.dart";

class AiTranslateSettingsPage extends StatefulWidget {
  const AiTranslateSettingsPage({super.key});

  @override
  State<AiTranslateSettingsPage> createState() =>
      _AiTranslateSettingsPageState();
}

class _AiTranslateSettingsPageState extends State<AiTranslateSettingsPage> {
  late final AiTranslateSettingsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = AiTranslateSettingsViewModel();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, child) {
        final viewModel = _viewModel;
        return Scaffold(
          appBar: AppBar(title: Text(locale.settings)),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: ListView(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 12,
                  // See the Hunspell page: keep the last row clear of the navigation bar.
                  bottom: 12 + MediaQuery.viewPaddingOf(context).bottom,
                ),
                children: [
                  _SettingsCard(
                    child: AppDropdown<bool>(
                      value: viewModel.isRichOutput,
                      label: locale.outputType,
                      prefixIcon: const Icon(Icons.tune_rounded),
                      items: [
                        DropdownMenuItem(
                          value: true,
                          child: Text(locale.richOutput),
                        ),
                        DropdownMenuItem(
                          value: false,
                          child: Text(locale.simpleOutput),
                        ),
                      ],
                      onChanged: (bool? newValue) {
                        if (newValue != null) {
                          unawaited(viewModel.setRichOutput(newValue));
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SettingsCard(
                    padding: EdgeInsets.zero,
                    child: SwitchListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      secondary: const Icon(Icons.history_rounded),
                      title: Text(locale.enableTranslationHistory),
                      value: viewModel.enableTranslationHistory,
                      onChanged: viewModel.setEnableTranslationHistory,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SettingsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          locale.sourceLanguageMode,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        AdaptiveSegmentedButton<String>(
                          segments: [
                            ButtonSegment(
                              value: "fixed",
                              label: Text(locale.aiSourceLanguageFixed),
                            ),
                            ButtonSegment(
                              value: "groupName",
                              label: Text(locale.aiSourceLanguageFromGroup),
                            ),
                          ],
                          selected: {viewModel.sourceLanguageMode},
                          onSelectionChanged: (selection) {
                            unawaited(
                              viewModel.setSourceLanguageMode(selection.first),
                            );
                          },
                        ),
                        if (viewModel.sourceLanguageMode == "fixed")
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  locale.sourceLanguage,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                              TextButton(
                                onPressed: () => showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  useSafeArea: true,
                                  builder: (_) => FractionallySizedBox(
                                    heightFactor: 0.85,
                                    child: LanguagePicker(
                                      selectedLanguage:
                                          viewModel.sourceLanguage,
                                      isSource: true,
                                      onLanguageSelected: (code) {
                                        unawaited(
                                          viewModel.setSourceLanguage(code),
                                        );
                                        Navigator.pop(context);
                                      },
                                    ),
                                  ),
                                ),
                                child: Text(
                                  localizedLanguageName(
                                    viewModel.sourceLanguage,
                                    locale,
                                  ),
                                ),
                              ),
                            ],
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              locale.aiSourceLanguageFromGroupDescription,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SettingsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          locale.entryTranslationDefaultSource,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          locale.entryTranslationSourceHint,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: 8),
                        const EntryTranslationSourcePanel(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 4),
                    child: Text(
                      locale.translationSources,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      locale.translationSourcesHint,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: viewModel.sourceOrder.length,
                    onReorderItem: viewModel.reorderSources,
                    itemBuilder: (context, index) {
                      final id = viewModel.sourceOrder[index];
                      final source = translationSourceById(id)!;
                      return _SourceSettingsTile(
                        key: ValueKey(id),
                        viewModel: viewModel,
                        source: source,
                        index: index,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant
              .withValues(alpha: 0.4),
        ),
      ),
      child: Padding(
        padding: padding ?? const EdgeInsets.all(16.0),
        child: child,
      ),
    );
  }
}

/// One source row: drag handle, badge+name, config state, enable switch.
/// Expands to show config fields for key-based sources when enabled.
class _SourceSettingsTile extends StatelessWidget {
  const _SourceSettingsTile({
    super.key,
    required this.viewModel,
    required this.source,
    required this.index,
  });

  final AiTranslateSettingsViewModel viewModel;
  final TranslationSource source;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = AppLocalizations.of(context)!;
    final enabled = viewModel.enabledSources.contains(source.id);
    final configured = source.isConfigured;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        children: [
          ListTile(
            leading: ReorderableDragStartListener(
              index: index,
              child: const Icon(Icons.drag_handle),
            ),
            title: Text(
              source.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: source.requiresConfig
                ? Text(
                    configured ? locale.configured : locale.notConfigured,
                    style: TextStyle(
                      color: configured
                          ? theme.colorScheme.primary
                          : theme.colorScheme.error,
                    ),
                  )
                : Text(locale.freeSource),
            trailing: Switch(
              value: enabled,
              onChanged: (v) => viewModel.setSourceEnabled(source.id, v),
            ),
          ),
          if (source.isOnDevice || (enabled && source.requiresConfig))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _SourceConfigFields(viewModel: viewModel, source: source),
            ),
        ],
      ),
    );
  }
}

class _SourceConfigFields extends StatelessWidget {
  const _SourceConfigFields({required this.viewModel, required this.source});

  final AiTranslateSettingsViewModel viewModel;
  final TranslationSource source;

  @override
  Widget build(BuildContext context) {
    if (source.id == offlineSource.id) {
      return const BergamotPackConfig();
    }
    if (source.id == companionAppSource.id) {
      return const OfflineSetup();
    }
    if (source.isAi) {
      final locale = AppLocalizations.of(context)!;
      return Row(
        children: [
          Expanded(
            child: Text(
              locale.configureInAiSettings,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          TextButton.icon(
            icon: const Icon(Icons.open_in_new, size: 16),
            label: Text(locale.openAiSettings),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AiSettingsPage()),
              );
              // The configured state may have changed in AI
              // Settings; refresh so the tile doesn't keep showing
              // a stale "Not configured".
              viewModel.refresh();
            },
          ),
        ],
      );
    }
    final l10n = AppLocalizations.of(context)!;
    switch (source.id) {
      case "proton":
        return ProtonKeyField(refresh: viewModel.refresh);
      case "deeplx":
        return TextFormField(
          controller: viewModel.deeplxUrlController,
          decoration: const InputDecoration(
            labelText: "DeepLX URL",
            prefixIcon: Icon(Icons.link_rounded),
          ),
          onChanged: viewModel.setDeeplxUrl,
        );
      case "deepl":
        return _keyField(
          controller: viewModel.deeplApiKeyController,
          label: l10n.deeplApiKeyLabel,
          onChanged: viewModel.setDeeplApiKey,
        );
      case "googleCloud":
        return _keyField(
          controller: viewModel.googleCloudApiKeyController,
          label: l10n.googleCloudApiKeyLabel,
          onChanged: viewModel.setGoogleCloudApiKey,
        );
      case "azure":
        return Column(
          children: [
            _keyField(
              controller: viewModel.azureApiKeyController,
              label: l10n.azureApiKeyLabel,
              onChanged: viewModel.setAzureApiKey,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: viewModel.azureRegionController,
              decoration: InputDecoration(
                labelText: l10n.azureRegionLabel,
                prefixIcon: Icon(Icons.public_rounded),
              ),
              onChanged: viewModel.setAzureRegion,
            ),
          ],
        );
      case "yandex":
        return Column(
          children: [
            _keyField(
              controller: viewModel.yandexApiKeyController,
              label: l10n.yandexApiKeyLabel,
              onChanged: viewModel.setYandexApiKey,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: viewModel.yandexFolderIdController,
              decoration: InputDecoration(
                labelText: l10n.yandexFolderIdLabel,
                prefixIcon: Icon(Icons.folder_outlined),
              ),
              onChanged: viewModel.setYandexFolderId,
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _keyField({
    required TextEditingController controller,
    required String label,
    required ValueChanged<String> onChanged,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: true,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.key_rounded),
      ),
      onChanged: onChanged,
    );
  }
}
