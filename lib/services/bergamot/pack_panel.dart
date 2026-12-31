import "dart:async";
import "dart:io";

import "package:ciyue/services/bergamot/language_packs.dart"
    show installedPairs;
import "package:ciyue/services/offline_translator.dart";
import "package:ciyue/services/translation_sources.dart"
    show
        companionAppSource,
        offlineSource,
        offlineTranslationBackend,
        setOfflineTranslationBackend;
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/language_names.dart";
import "package:ciyue/ui/pages/store/tinytranslate_page.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";

/// Shows installed Bergamot language packs and links to the Store where they
/// are installed/uninstalled. Package downloads are handled entirely by the
/// Store, so there is only one distribution pipeline.
class BergamotPackConfig extends StatefulWidget {
  const BergamotPackConfig({super.key});
  @override
  State<BergamotPackConfig> createState() => _BergamotPackConfigState();
}

class _BergamotPackConfigState extends State<BergamotPackConfig> {
  Set<String> installed = {};

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final pairs = await installedPairs();
    if (mounted) setState(() => installed = pairs);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (Platform.isAndroid)
          ListTile(
            title: Text(l.tinyName),
            trailing: Text(l.storeTitle),
            onTap: () => openTinyStore(context),
          ),
        ListTile(
          title: Text(l.bergamotTitle(l.localModels, installed.length)),
          subtitle: installed.isEmpty
              ? null
              : Text(
                  installed
                      .map(
                        (pair) => pair
                            .split("-")
                            .map(
                              (code) => localizedLanguageName(
                                code == "zh_hant" ? "zh_TW" : code,
                                l,
                              ),
                            )
                            .join(" → "),
                      )
                      .join("\n"),
                ),
          trailing: TextButton(
            onPressed: () => context.push("/store?type=translation_model"),
            child: Text(l.manageTranslationModels),
          ),
        ),
      ],
    );
  }
}

/// Shared on-device backend selector (Bergamot language packs vs the davidv
/// companion app). Reads and writes the unified [offlineTranslationBackend], so
/// every host that embeds this panel stays in sync without its own toggle state.
class PackPanel extends StatefulWidget {
  const PackPanel({super.key});
  @override
  State<PackPanel> createState() => _PackPanelState();
}

class _PackPanelState extends State<PackPanel> {
  bool get external => offlineTranslationBackend.value == companionAppSource.id;

  @override
  void initState() {
    super.initState();
    offlineTranslationBackend.addListener(_onBackendChanged);
  }

  @override
  void dispose() {
    offlineTranslationBackend.removeListener(_onBackendChanged);
    super.dispose();
  }

  void _onBackendChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          title: Text(l.useCompanionTranslator),
          value: external,
          onChanged: (v) => unawaited(
            setOfflineTranslationBackend(
              v ? companionAppSource.id : offlineSource.id,
            ),
          ),
        ),
        if (external) const OfflineSetup() else const BergamotPackConfig(),
      ],
    );
  }
}
