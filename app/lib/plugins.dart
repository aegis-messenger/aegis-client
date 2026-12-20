import 'dart:collection';

/// Client-side capability-checked Plugin Host for Aegis 1.0.0.
/// Mirrors `packages/aegis_plugin_sdk` so built-in and community Dart plugins
/// run with explicit user-granted permissions and zero key access.

enum AegisPluginPermission {
  messagesTransform,
  slashCommands,
  composerActions,
}

class AegisPluginInfo {
  final String id;
  final String name;
  final String version;
  final String description;
  final Set<AegisPluginPermission> requestedPermissions;

  const AegisPluginInfo({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.requestedPermissions,
  });
}

abstract class ClientPlugin {
  AegisPluginInfo get info;
  String? transformOutgoing(String text) => null;
  String? handleCommand(String command, String args) => null;
}

class _InstalledPlugin {
  final ClientPlugin plugin;
  bool enabled;
  final Set<AegisPluginPermission> granted;
  _InstalledPlugin(this.plugin, this.enabled, this.granted);
}

class AegisPluginHost {
  final Map<String, _InstalledPlugin> _plugins = {};
  AegisPluginHost();

  UnmodifiableListView<AegisPluginInfo> get installed =>
      UnmodifiableListView(_plugins.values.map((e) => e.plugin.info));

  void register(
    ClientPlugin plugin, {
    bool enabled = true,
    Set<AegisPluginPermission>? grantedPermissions,
  }) {
    final granted =
        grantedPermissions ?? Set.of(plugin.info.requestedPermissions);
    _plugins[plugin.info.id] = _InstalledPlugin(plugin, enabled, granted);
  }

  void setEnabled(String id, bool enabled) {
    final entry = _plugins[id];
    if (entry != null) entry.enabled = enabled;
  }

  bool isEnabled(String id) => _plugins[id]?.enabled ?? false;

  String applyOutgoingHooks(String input) {
    var current = input;
    for (final entry in _plugins.values) {
      if (!entry.enabled) continue;
      if (!entry.granted.contains(AegisPluginPermission.messagesTransform)) {
        continue;
      }
      final next = entry.plugin.transformOutgoing(current);
      if (next != null) current = next;
    }
    return current;
  }

  String? runSlashCommand(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('/')) return null;
    final space = trimmed.indexOf(' ');
    final cmd = (space == -1 ? trimmed.substring(1) : trimmed.substring(1, space))
        .toLowerCase();
    final args = space == -1 ? '' : trimmed.substring(space + 1).trim();
    for (final entry in _plugins.values) {
      if (!entry.enabled) continue;
      if (!entry.granted.contains(AegisPluginPermission.slashCommands)) {
        continue;
      }
      final result = entry.plugin.handleCommand(cmd, args);
      if (result != null) return result;
    }
    return null;
  }

  factory AegisPluginHost.withDefaults() {
    final host = AegisPluginHost();
    host.register(CalcSlashPlugin());
    host.register(TypographyPlugin(), enabled: false);
    return host;
  }
}

/// Built-in example plugin: `/calc <a> <op> <b>` (safe arithmetic, no eval).
class CalcSlashPlugin extends ClientPlugin {
  @override
  AegisPluginInfo get info => const AegisPluginInfo(
    id: 'aegis.builtin.calc',
    name: 'Quick Calc',
    version: '1.0.0',
    description: 'Evaluates simple /calc arithmetic commands locally.',
    requestedPermissions: {AegisPluginPermission.slashCommands},
  );

  @override
  String? handleCommand(String command, String args) {
    if (command != 'calc') return null;
    final match = RegExp(
      r'^\s*(-?\d+(?:\.\d+)?)\s*([+\-*/])\s*(-?\d+(?:\.\d+)?)\s*$',
    ).firstMatch(args);
    if (match == null) {
      return 'Usage: /calc <number> <+|-|*|/> <number>';
    }
    final a = double.parse(match.group(1)!);
    final op = match.group(2)!;
    final b = double.parse(match.group(3)!);
    if (op == '/' && b == 0) return 'Error: division by zero';
    final res = switch (op) {
      '+' => a + b,
      '-' => a - b,
      '*' => a * b,
      '/' => a / b,
      _ => 0.0,
    };
    final formatted = res == res.truncateToDouble()
        ? res.toInt().toString()
        : res.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
    return '$args = $formatted';
  }
}

/// Built-in example plugin: clean typographic arrows & dashes on outgoing text.
class TypographyPlugin extends ClientPlugin {
  @override
  AegisPluginInfo get info => const AegisPluginInfo(
    id: 'aegis.builtin.typography',
    name: 'Smart Typography',
    version: '1.0.0',
    description: 'Converts -> to → and -- to — in outgoing messages.',
    requestedPermissions: {AegisPluginPermission.messagesTransform},
  );

  @override
  String? transformOutgoing(String text) =>
      text.replaceAll('->', '→').replaceAll('--', '—');
}
