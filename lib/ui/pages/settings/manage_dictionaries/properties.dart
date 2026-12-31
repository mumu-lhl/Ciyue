import "dart:async";

import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/settings/manage_dictionaries/full_text_index_section.dart";
import "package:ciyue/viewModels/dictionary_properties_view_model.dart";
import "package:material_ui/material_ui.dart";

class PropertiesDictionaryPage extends StatefulWidget {
  final String path;
  final int id;

  const PropertiesDictionaryPage({
    super.key,
    required this.path,
    required this.id,
  });

  @override
  State<PropertiesDictionaryPage> createState() =>
      _PropertiesDictionaryPageState();
}

class _PropertiesDictionaryPageState extends State<PropertiesDictionaryPage> {
  late final DictionaryPropertiesViewModel _model;

  @override
  void initState() {
    super.initState();
    _model = DictionaryPropertiesViewModel();
    unawaited(_model.fetchProperties(widget.path, widget.id));
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: ListenableBuilder(
        listenable: _model,
        builder: (context, child) {
          if (_model.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          return Container(
            constraints: const BoxConstraints(maxWidth: 500),
            child: ListView(
              // See the Hunspell page: keep the last row clear of the navigation bar.
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewPaddingOf(context).bottom,
              ),
              children: [
                ListTile(
                  title: Text(AppLocalizations.of(context)!.title),
                  subtitle: Text(_model.title),
                ),
                ListTile(
                  title: Text(
                    AppLocalizations.of(context)!.totalNumberOfEntries,
                  ),
                  subtitle: Text(_model.entriesTotal.toString()),
                ),
                FullTextIndexSection(path: widget.path, id: widget.id),
              ],
            ),
          );
        },
      ),
    );
  }
}
