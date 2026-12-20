import 'package:material_ui/material_ui.dart';

import 'input_page.dart';
import 'l10n.dart';
import 'plugins.dart';

/// Settings -> Plugins page for Aegis Client 1.0.0.
class PluginsPage extends StatefulWidget {
  final AegisPluginHost host;
  const PluginsPage(this.host, {super.key});

  @override
  State<PluginsPage> createState() => _PluginsPageState();
}

class _PluginsPageState extends State<PluginsPage> {
  final _testController = TextEditingController(text: '/calc 16 * 8');
  String _testOutput = '';

  @override
  void dispose() {
    _testController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DetailPage(
      title: Text(context.tr('Plugins')),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(
              'Capability-based Dart plugins run locally with explicit permissions and never access keys or recovery words.',
            ),
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          for (final info in widget.host.installed)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: SwitchListTile(
                title: Text('${info.name} · v${info.version}'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(info.description),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final p in info.requestedPermissions)
                          Chip(
                            label: Text(
                              p.name,
                              style: const TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                ),
                value: widget.host.isEnabled(info.id),
                onChanged: (v) =>
                    setState(() => widget.host.setEnabled(info.id, v)),
              ),
            ),
          const SizedBox(height: 12),
          Text(
            context.tr('Try a plugin command'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _testController,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: '/calc 16 * 8',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  final raw = _testController.text;
                  final out =
                      widget.host.runSlashCommand(raw) ??
                      widget.host.applyOutgoingHooks(raw);
                  setState(() => _testOutput = out);
                },
                child: Text(context.tr('Run')),
              ),
            ],
          ),
          if (_testOutput.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_testOutput),
            ),
          ],
        ],
      ),
    );
  }
}
