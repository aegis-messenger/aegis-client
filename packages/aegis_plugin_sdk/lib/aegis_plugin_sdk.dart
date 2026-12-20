/// Capability-based Plugin SDK for Aegis Messenger 1.0.0.
///
/// Plugins never receive direct access to cryptographic keys, recovery phrases,
/// or private databases (`signal.db`, `groups.db`, `client.box`).
library aegis_plugin_sdk;

enum PluginPermission {
  messagesTransform,
  slashCommands,
  composerActions,
  uiSettings,
}

class PluginManifest {
  final String id;
  final String name;
  final String version;
  final String description;
  final String minAegisVersion;
  final Set<PluginPermission> permissions;

  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    this.minAegisVersion = '1.0.0',
    this.permissions = const {},
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'version': version,
    'description': description,
    'minAegisVersion': minAegisVersion,
    'permissions': permissions.map((p) => p.name).toList(),
  };
}

class SlashCommandResult {
  final String outputText;
  final bool sendToChat;

  const SlashCommandResult({
    required this.outputText,
    this.sendToChat = false,
  });
}

class ComposerActionItem {
  final String id;
  final String label;
  final String insertText;

  const ComposerActionItem({
    required this.id,
    required this.label,
    required this.insertText,
  });
}

class PluginContext {
  final PluginManifest manifest;
  final Set<PluginPermission> grantedPermissions;

  const PluginContext({
    required this.manifest,
    required this.grantedPermissions,
  });

  bool hasPermission(PluginPermission permission) =>
      grantedPermissions.contains(permission);
}

abstract class AegisPlugin {
  PluginManifest get manifest;

  Future<void> onLoad(PluginContext context) async {}

  Future<void> onUnload() async {}

  /// Optional outgoing message transformation hook.
  String? onTransformOutgoing(String text, PluginContext context) => null;

  /// Optional slash command handler (e.g. `/calc 2+2`).
  SlashCommandResult? onSlashCommand(
    String command,
    String args,
    PluginContext context,
  ) => null;

  /// Optional composer quick actions.
  List<ComposerActionItem> composerActions(PluginContext context) => const [];
}
