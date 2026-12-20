import 'package:material_ui/material_ui.dart';

import 'input_page.dart';
import 'l10n.dart';
import 'protocol.dart';

/// Settings -> Security & Privacy page for Aegis Client 1.0.0.
class SecurityPrivacyPage extends StatefulWidget {
  final Json initial;
  const SecurityPrivacyPage(this.initial, {super.key});

  @override
  State<SecurityPrivacyPage> createState() => _SecurityPrivacyPageState();
}

class _SecurityPrivacyPageState extends State<SecurityPrivacyPage> {
  late final values = <String, dynamic>{
    'fsOnly1on1': true,
    'trafficPadding': true,
    'sealedSender': true,
    'disappearingTtl': 0,
    ...widget.initial,
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const ttlOptions = {
      0: 'Off',
      30: '30 sec',
      300: '5 min',
      3600: '1 hour',
      86400: '24 hours',
      604800: '7 days',
    };

    return DetailPage(
      title: Text(context.tr('Security & Privacy')),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_user_rounded, color: colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr(
                      '1:1 chats use libsignal (PQXDH + Double Ratchet). Groups use OpenMLS.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr('Forward-Secrecy Only (1:1)')),
            subtitle: Text(
              context.tr(
                'Do not duplicate 1:1 Double Ratchet messages into the 24-word on-chain archive.',
              ),
            ),
            value: values['fsOnly1on1'] == true,
            onChanged: (v) => setState(() => values['fsOnly1on1'] = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr('Fixed-Bucket Traffic Padding')),
            subtitle: Text(
              context.tr(
                'Pads encrypted payloads to fixed size buckets (256B–64KiB) to resist length analysis.',
              ),
            ),
            value: values['trafficPadding'] == true,
            onChanged: (v) => setState(() => values['trafficPadding'] = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr('Sealed Sender Envelopes')),
            subtitle: Text(
              context.tr(
                'Wraps relay payloads in ephemeral X25519 encryption so nodes cannot see the sender.',
              ),
            ),
            value: values['sealedSender'] == true,
            onChanged: (v) => setState(() => values['sealedSender'] = v),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr('Default Disappearing Messages Timer'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final entry in ttlOptions.entries)
                ChoiceChip(
                  label: Text(context.tr(entry.value)),
                  selected: values['disappearingTtl'] == entry.key,
                  onSelected: (_) =>
                      setState(() => values['disappearingTtl'] = entry.key),
                ),
            ],
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context, values),
          child: Text(context.tr('Save')),
        ),
      ],
    );
  }
}
