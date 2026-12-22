import "dart:async";

import "package:ciyue/repositories/chat_scenarios.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/ai.dart";
import "package:ciyue/ui/core/speech.dart";
import "package:ciyue/ui/core/e_ink.dart";
import "package:ciyue/ui/pages/chat/chat_image_viewer.dart";
import "package:ciyue/ui/pages/chat/chat_sessions_page.dart";
import "package:ciyue/utils.dart";
import "package:ciyue/viewModels/chat_view_model.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:go_router/go_router.dart";
import "package:gpt_markdown/gpt_markdown.dart";
import "package:image_picker/image_picker.dart";

import "dart:io";
import "dart:math" as math;

class ChatPage extends StatefulWidget {
  final String? initialContext;

  const ChatPage({super.key, this.initialContext});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late final ChatViewModel _viewModel;
  final _scrollController = ScrollController();

  /// When on, sending generates an image from the prompt instead
  /// of chatting.
  bool _imageMode = false;

  @override
  void initState() {
    super.initState();
    _viewModel = ChatViewModel(initialContext: widget.initialContext);
    _viewModel.addListener(_scrollToBottom);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_scrollToBottom);
    _viewModel.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        // This runs on every streamed token, so a 200 ms tween restarts for
        // the whole answer. An e-ink panel shows the jump as a single frame
        // instead of a smear.
        if (eInkMotionless) {
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
          return;
        }
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = isLargeScreen(context);
    final locale = AppLocalizations.of(context)!;

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, child) {
        final model = _viewModel;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              model.scenario != null
                  ? _scenarioTitle(context, model.scenario!)
                  : widget.initialContext != null
                  ? "${locale.aiChat} - ${widget.initialContext}"
                  : locale.aiChat,
            ),
            actions: [
              IconButton(
                tooltip: locale.newChat,
                icon: const Icon(Icons.add_comment_outlined),
                onPressed: model.newSession,
              ),
              IconButton(
                tooltip: locale.chatHistory,
                icon: const Icon(Icons.history),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatSessionsPage(viewModel: model),
                  ),
                ),
              ),
              if (model.scenario != null)
                IconButton(
                  tooltip: locale.exitScenario,
                  icon: const Icon(Icons.exit_to_app),
                  onPressed: model.clearChat,
                ),
              if (model.messages.isNotEmpty && model.scenario == null)
                IconButton(
                  tooltip: locale.clearChat,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: model.clearChat,
                ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isDesktop ? 800 : 600),
              child: Column(
                children: [
                  Expanded(
                    child: model.messages.isEmpty
                        ? _buildEmptyState(context)
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemCount:
                                model.messages.length +
                                (model.isStreaming ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == model.messages.length) {
                                return const _TypingIndicator();
                              }
                              final message = model.messages[index];
                              // Skip empty placeholder while streaming
                              if (!message.isUser &&
                                  message.text.isEmpty &&
                                  message.imagePaths.isEmpty &&
                                  model.isStreaming) {
                                return const SizedBox.shrink();
                              }
                              return ChatBubble(
                                message: message.text,
                                isUser: message.isUser,
                                imagePaths: message.imagePaths,
                                onExtractVocabulary: model.extractVocabulary,
                                onSaveWord: model.saveWordToWordbook,
                              );
                            },
                          ),
                  ),
                  if (!model.aiConfigured) _buildConfigurationBanner(context),
                  _buildInputArea(context, model),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final locale = AppLocalizations.of(context)!;
    final scenarioManager = ChatScenarioManager();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 64,
            color: theme.colorScheme.primary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            widget.initialContext != null
                ? locale.askAboutWord(widget.initialContext!)
                : locale.startConversation,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                locale.chooseScenario,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              IconButton(
                iconSize: 18,
                icon: const Icon(Icons.settings_outlined),
                tooltip: locale.manageScenarios,
                onPressed: () => _showScenarioManager(context, scenarioManager),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: scenarioManager,
            builder: (context, _) => Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final scenario in scenarioManager.allScenarios)
                  ActionChip(
                    avatar: Icon(_scenarioIcon(scenario.id), size: 18),
                    label: Text(_scenarioTitle(context, scenario)),
                    onPressed: () => _viewModel.startScenario(scenario),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _scenarioIcon(String id) {
    switch (id) {
      case "restaurant":
        return Icons.restaurant;
      case "travel":
        return Icons.flight;
      case "business":
        return Icons.business_center;
      case "shopping":
        return Icons.shopping_bag;
      default:
        return Icons.chat;
    }
  }

  String _scenarioTitle(BuildContext context, ChatScenario scenario) {
    // Custom scenarios store the actual title in titleKey.
    if (scenario.id.startsWith("custom_")) {
      return scenario.titleKey;
    }
    final locale = AppLocalizations.of(context)!;
    switch (scenario.id) {
      case "restaurant":
        return locale.scenarioRestaurant;
      case "travel":
        return locale.scenarioTravel;
      case "business":
        return locale.scenarioBusiness;
      case "shopping":
        return locale.scenarioShopping;
      default:
        return locale.scenarioDaily;
    }
  }

  void _showScenarioManager(BuildContext context, ChatScenarioManager manager) {
    showDialog(
      context: context,
      builder: (context) => _ScenarioManagerDialog(manager: manager),
    );
  }

  /// Shown while the current AI provider lacks a model or API key:
  /// without it, sending a message used to be a silent no-op that
  /// looked exactly like a broken feature. Names what is missing
  /// and links straight to AI Settings.
  Widget _buildConfigurationBanner(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final gaps = aiConfigurationGaps(settings.aiProvider);
    final problems = [
      if (gaps.missingModel) locale.aiMissingModel,
      if (gaps.missingApiKey) locale.aiMissingApiKey,
    ].join(" ");
    return Container(
      width: double.infinity,
      color: theme.colorScheme.errorContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber,
            size: 20,
            color: theme.colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              problems,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              await context.push("/settings/ai_settings");
              if (mounted) setState(() {});
            },
            child: Text(locale.openAiSettings),
          ),
        ],
      ),
    );
  }

  void _send(ChatViewModel model) {
    if (_imageMode) {
      unawaited(model.generateImage());
    } else {
      unawaited(model.sendMessage());
    }
  }

  Future<void> _pickImage(ChatViewModel model, ImageSource source) async {
    final picked = await ImagePicker().pickImage(source: source);
    if (picked != null) {
      await model.addPendingImage(picked.path);
    }
  }

  void _showAttachSheet(BuildContext context, ChatViewModel model) {
    final locale = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(locale.fromGallery),
              onTap: () {
                Navigator.pop(context);
                unawaited(_pickImage(model, ImageSource.gallery));
              },
            ),
            if (Platform.isAndroid || Platform.isIOS)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(locale.takePhoto),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_pickImage(model, ImageSource.camera));
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showImageModelPicker(
    BuildContext context,
    ChatViewModel model,
  ) async {
    final locale = AppLocalizations.of(context)!;
    final known = ModelProviderManager.getImageModels(settings.aiProvider);
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(locale.imageModel),
        children: [
          for (final info in known)
            ListTile(
              title: Text(info.shownName),
              subtitle: Text(info.originName),
              trailing: model.currentImageModel == info.originName
                  ? const Icon(Icons.check)
                  : null,
              onTap: () => Navigator.pop(context, info.originName),
            ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(locale.enterCustomModel),
            onTap: () => Navigator.pop(context, ""),
          ),
        ],
      ),
    );
    if (selected == null || !context.mounted) return;
    if (selected.isNotEmpty) {
      await model.setImageModel(selected);
      return;
    }
    // Custom model id typed by hand.
    final controller = TextEditingController(text: model.currentImageModel);
    final custom = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(locale.imageModel),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: locale.enterCustomModel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(locale.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(locale.confirm),
          ),
        ],
      ),
    );
    if (custom != null && custom.isNotEmpty) {
      await model.setImageModel(custom);
    }
  }

  Widget _buildPendingImagesRow(ChatViewModel model) {
    return Container(
      height: 72,
      padding: const EdgeInsets.only(bottom: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: model.pendingImagePaths.length,
        itemBuilder: (context, index) {
          final path = model.pendingImagePaths[index];
          return Stack(
            children: [
              Container(
                width: 64,
                height: 64,
                margin: const EdgeInsets.only(right: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                right: 4,
                child: GestureDetector(
                  onTap: () => model.removePendingImage(path),
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(2),
                    child: const Icon(
                      Icons.close,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildImageModeBar(BuildContext context, ChatViewModel model) {
    final locale = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    if (!model.imageGenerationSupported) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          locale.providerNoImageGeneration,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(locale.imageModel, style: theme.textTheme.labelLarge),
          const SizedBox(width: 8),
          ActionChip(
            label: Text(
              model.currentImageModel.isEmpty ? "—" : model.currentImageModel,
            ),
            onPressed: () => _showImageModelPicker(context, model),
          ),
        ],
      ),
    );
  }

  Widget _buildInputArea(BuildContext context, ChatViewModel model) {
    final locale = AppLocalizations.of(context)!;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (model.pendingImagePaths.isNotEmpty)
              _buildPendingImagesRow(model),
            if (_imageMode) _buildImageModeBar(context, model),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: locale.attachImage,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  onPressed: _imageMode
                      ? null
                      : () => _showAttachSheet(context, model),
                ),
                IconButton(
                  tooltip: locale.generateImage,
                  icon: Icon(
                    Icons.brush_outlined,
                    color: _imageMode
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                  onPressed: () => setState(() => _imageMode = !_imageMode),
                ),
                Expanded(
                  child: Focus(
                    focusNode: model.focusNode,
                    onKeyEvent: (node, event) {
                      if (event.logicalKey == LogicalKeyboardKey.enter &&
                          !HardwareKeyboard.instance.isControlPressed &&
                          !HardwareKeyboard.instance.isShiftPressed) {
                        if (event is KeyDownEvent) {
                          _send(model);
                        }
                        return KeyEventResult.handled;
                      }
                      return KeyEventResult.ignored;
                    },
                    child: TextField(
                      onSubmitted: (_) => _send(model),
                      controller: model.textController,
                      maxLines: null,
                      textInputAction: TextInputAction.send,
                      decoration: InputDecoration(
                        hintText: _imageMode
                            ? locale.describeImage
                            : locale.typeMessage,
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.0),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        suffixIcon: Padding(
                          padding: const EdgeInsets.only(right: 4.0),
                          child: IconButton(
                            icon: model.isStreaming
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: EInkAwareSpinner(
                                      size: 20,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.send),
                            onPressed: model.isStreaming
                                ? null
                                : () => _send(model),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();

  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    // Without the loop the dots stay at the frame the controller starts on,
    // which reads as a static "…" on an e-ink panel.
    if (!eInkMotionless) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
        ),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (index) {
                final delay = index * 0.2;
                final value = (_controller.value - delay).clamp(0.0, 1.0);
                final opacity =
                    (0.3 + 0.7 * (0.5 + 0.5 * math.sin(value * 6.28))).clamp(
                      0.0,
                      1.0,
                    );
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Opacity(
                    opacity: opacity,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurfaceVariant,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}

class ChatBubble extends StatelessWidget {
  final String message;
  final bool isUser;
  final List<String> imagePaths;
  final Future<List<String>> Function(String)? onExtractVocabulary;
  final Future<bool> Function(String)? onSaveWord;

  const ChatBubble({
    super.key,
    required this.message,
    required this.isUser,
    this.imagePaths = const [],
    this.onExtractVocabulary,
    this.onSaveWord,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isUser
                ? theme.colorScheme.primaryContainer
                : theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isUser ? 18 : 4),
              bottomRight: Radius.circular(isUser ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final path in imagePaths)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatImageViewerPage(path: path),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(path),
                        width: 220,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox(
                          width: 220,
                          height: 120,
                          child: Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ),
                  ),
                ),
              if (message.isNotEmpty)
                if (isUser)
                  SelectableText(
                    message,
                    style: TextStyle(
                      color: theme.colorScheme.onPrimaryContainer,
                      height: 1.4,
                    ),
                  )
                else
                  SelectionArea(
                    child: GptMarkdown(
                      message,
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        height: 1.4,
                      ),
                    ),
                  ),
              if (!isUser && message.isNotEmpty)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      iconSize: 16,
                      visualDensity: VisualDensity.compact,
                      tooltip: AppLocalizations.of(context)!.readAloud,
                      icon: const Icon(Icons.volume_up_outlined),
                      onPressed: () => toggleSpeech(context, message),
                    ),
                    IconButton(
                      iconSize: 16,
                      visualDensity: VisualDensity.compact,
                      tooltip: AppLocalizations.of(context)!.extractVocabulary,
                      icon: const Icon(Icons.school_outlined),
                      onPressed: () {
                        if (onExtractVocabulary != null && onSaveWord != null) {
                          _showVocabularyDialog(
                            context,
                            message,
                            onExtractVocabulary!,
                            onSaveWord!,
                          );
                        }
                      },
                    ),
                    IconButton(
                      iconSize: 16,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.copy),
                      onPressed: () {
                        unawaited(
                          Clipboard.setData(ClipboardData(text: message)),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(AppLocalizations.of(context)!.copied),
                            duration: const Duration(seconds: 1),
                          ),
                        );
                      },
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

void _showVocabularyDialog(
  BuildContext context,
  String message,
  Future<List<String>> Function(String) onExtract,
  Future<bool> Function(String) onSave,
) {
  showDialog(
    context: context,
    builder: (context) => _VocabularyDialog(
      message: message,
      onExtract: onExtract,
      onSave: onSave,
    ),
  );
}

class _VocabularyDialog extends StatefulWidget {
  final String message;
  final Future<List<String>> Function(String) onExtract;
  final Future<bool> Function(String) onSave;

  const _VocabularyDialog({
    required this.message,
    required this.onExtract,
    required this.onSave,
  });

  @override
  State<_VocabularyDialog> createState() => _VocabularyDialogState();
}

class _VocabularyDialogState extends State<_VocabularyDialog> {
  List<String>? _words;
  final Set<String> _saved = {};

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.onExtract(widget.message).then((words) {
        if (mounted) {
          setState(() => _words = words);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(locale.extractVocabulary),
      content: SizedBox(
        width: double.maxFinite,
        child: _words == null
            ? const Center(child: CircularProgressIndicator())
            : _words!.isEmpty
            ? Text(locale.noVocabularyFound)
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final word in _words!)
                    FilterChip(
                      label: Text(word),
                      selected: _saved.contains(word),
                      onSelected: (selected) async {
                        if (selected) {
                          final messenger = ScaffoldMessenger.of(context);
                          final ok = await widget.onSave(word);
                          if (!mounted) return;
                          if (ok) {
                            setState(() => _saved.add(word));
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(locale.savedToWordbook),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          } else {
                            // Most likely already in the wordbook —
                            // say so instead of silently doing nothing.
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(locale.alreadyInWordbook),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          }
                        }
                      },
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(locale.close),
        ),
      ],
    );
  }
}

class _ScenarioManagerDialog extends StatelessWidget {
  final ChatScenarioManager manager;

  const _ScenarioManagerDialog({required this.manager});

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(locale.manageScenarios),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: ListenableBuilder(
          listenable: manager,
          builder: (context, _) => ListView(
            children: [
              Text(
                locale.presetScenarios,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final s in ChatScenario.presets)
                SwitchListTile(
                  title: Text(_presetTitle(context, s)),
                  value: !manager.isPresetDisabled(s.id),
                  onChanged: (v) => manager.setPresetDisabled(s.id, !v),
                ),
              const Divider(),
              Text(
                locale.customScenarios,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final s in manager.customScenarios)
                ListTile(
                  title: Text(s.titleKey),
                  subtitle: Text(
                    s.systemPrompt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _showEditDialog(context, manager, s),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => manager.deleteScenario(s.id),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _showEditDialog(context, manager, null),
          child: Text(locale.addScenario),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(locale.close),
        ),
      ],
    );
  }

  String _presetTitle(BuildContext context, ChatScenario s) {
    final locale = AppLocalizations.of(context)!;
    switch (s.id) {
      case "restaurant":
        return locale.scenarioRestaurant;
      case "travel":
        return locale.scenarioTravel;
      case "business":
        return locale.scenarioBusiness;
      case "shopping":
        return locale.scenarioShopping;
      default:
        return locale.scenarioDaily;
    }
  }

  void _showEditDialog(
    BuildContext context,
    ChatScenarioManager manager,
    ChatScenario? existing,
  ) {
    final titleController = TextEditingController(
      text: existing?.titleKey ?? "",
    );
    final descController = TextEditingController(
      text: existing?.systemPrompt ?? "",
    );
    final locale = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          existing == null ? locale.addScenario : locale.editScenario,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: InputDecoration(labelText: locale.scenarioTitle),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descController,
              decoration: InputDecoration(
                labelText: locale.scenarioDescription,
              ),
              maxLines: 4,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(locale.close),
          ),
          FilledButton(
            onPressed: () {
              final title = titleController.text.trim();
              final desc = descController.text.trim();
              if (title.isNotEmpty && desc.isNotEmpty) {
                if (existing == null) {
                  unawaited(manager.addScenario(title, desc));
                } else {
                  unawaited(manager.updateScenario(existing.id, title, desc));
                }
                Navigator.pop(context);
              }
            },
            child: Text(locale.save),
          ),
        ],
      ),
    );
  }
}
