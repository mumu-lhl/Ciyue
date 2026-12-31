import "dart:io";

import "package:ciyue/services/toast.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/viewModels/file_manager.dart";
import "package:material_ui/material_ui.dart";
import "package:path/path.dart" as p;

class FileManagerPage extends StatefulWidget {
  const FileManagerPage({super.key});

  @override
  State<FileManagerPage> createState() => _FileManagerPageState();
}

class _FileManagerPageState extends State<FileManagerPage> {
  late final FileManagerViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = FileManagerViewModel();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _confirmAndDelete(
    BuildContext context,
    FileSystemEntity entity,
  ) async {
    final locale = AppLocalizations.of(context)!;
    final bool confirm =
        await showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(locale.confirmDelete),
              content: Text(
                locale.confirmDeleteMessage(p.basename(entity.path)),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(locale.cancel),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(locale.delete),
                ),
              ],
            );
          },
        ) ??
        false;

    if (confirm && context.mounted) {
      final success = await _viewModel.deleteEntity(entity);
      if (!success && _viewModel.errorMessage != null && context.mounted) {
        await ToastService.show(
          _viewModel.errorMessage!,
          context,
          type: ToastType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(locale.storageFileManager)),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, child) {
          if (_viewModel.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_viewModel.errorMessage != null) {
            return Center(child: Text(_viewModel.errorMessage!));
          }
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              // See the Hunspell page: keep the last row clear of the navigation bar.
              bottom: 12 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: Card(
              elevation: 0,
              color: theme.colorScheme.surfaceContainerLow,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.4,
                  ),
                ),
              ),
              child: ListView.separated(
                itemCount:
                    _viewModel.entities.length +
                    (_viewModel.isAtBaseDirectory ? 0 : 1),
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  indent: 52,
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.25,
                  ),
                ),
                itemBuilder: (context, index) {
                  if (!_viewModel.isAtBaseDirectory && index == 0) {
                    return ListTile(
                      leading: const Icon(Icons.arrow_back),
                      title: Text(locale.back),
                      onTap: _viewModel.navigateBack,
                    );
                  }
                  final actualIndex = _viewModel.isAtBaseDirectory
                      ? index
                      : index - 1;
                  final entity = _viewModel.entities[actualIndex];
                  final isDirectory = entity is Directory;
                  return ListTile(
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isDirectory
                            ? theme.colorScheme.primaryContainer.withValues(
                                alpha: 0.8,
                              )
                            : theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        isDirectory ? Icons.folder : Icons.insert_drive_file,
                        size: 18,
                        color: isDirectory
                            ? theme.colorScheme.onPrimaryContainer
                            : theme.colorScheme.onSurfaceVariant.withValues(
                                alpha: 0.7,
                              ),
                      ),
                    ),
                    title: Text(p.basename(entity.path)),
                    trailing: IconButton(
                      icon: Icon(Icons.delete, color: theme.colorScheme.error),
                      onPressed: () => _confirmAndDelete(context, entity),
                    ),
                    onTap: isDirectory
                        ? () => _viewModel.navigateToDirectory(entity)
                        : null, // No action for files
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
