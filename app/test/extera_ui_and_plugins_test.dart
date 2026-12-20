import 'dart:convert';

import 'package:aegis/appearance.dart';
import 'package:aegis/plugins.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AMOLED theme renders pure black surface and high-contrast containers', () {
    final theme = aegisTheme(Brightness.dark, 'Ocean', true);
    expect(theme.colorScheme.surface, equals(const Color(0xff000000)));
    expect(theme.scaffoldBackgroundColor, equals(const Color(0xff000000)));
    expect(theme.colorScheme.surfaceContainer, equals(const Color(0xff111317)));
  });

  test('Icon packs resolve distinct icons and .aegistheme JSON roundtrips', () {
    final solar = const AegisIcons(AegisIconPack.solar);
    final outline = const AegisIcons(AegisIconPack.minimalOutline);
    expect(solar.chats, isNot(equals(outline.chats)));
    expect(AegisIcons.parse('phosphor'), equals(AegisIconPack.phosphor));

    const preset = AegisThemePreset(
      name: 'Midnight AMOLED',
      themeMode: 'dark',
      accent: 'Amber',
      amoled: true,
      iconPack: 'solar',
      bubbleRadius: 22,
      avatarShape: 'squircle',
    );
    final decoded = AegisThemePreset.fromJson(
      jsonDecode(jsonEncode(preset.toJson())) as Map<String, dynamic>,
    );
    expect(decoded.name, equals('Midnight AMOLED'));
    expect(decoded.amoled, isTrue);
    expect(decoded.accent, equals('Amber'));
    expect(decoded.iconPack, equals('solar'));
    expect(decoded.bubbleRadius, equals(22));
  });

  test('Plugin host enforces permissions and runs built-in /calc & typography', () {
    final host = AegisPluginHost.withDefaults();
    expect(host.runSlashCommand('/calc 14 * 3'), equals('14 * 3 = 42'));
    expect(host.runSlashCommand('/calc 5 / 0'), equals('Error: division by zero'));

    // Typography plugin is disabled by default
    expect(host.applyOutgoingHooks('a -> b -- c'), equals('a -> b -- c'));
    host.setEnabled('aegis.builtin.typography', true);
    expect(host.applyOutgoingHooks('a -> b -- c'), equals('a → b — c'));

    // Permission enforcement: register without messagesTransform permission
    final restricted = AegisPluginHost();
    restricted.register(
      TypographyPlugin(),
      enabled: true,
      grantedPermissions: const {},
    );
    expect(restricted.applyOutgoingHooks('a -> b'), equals('a -> b'));
  });
}
