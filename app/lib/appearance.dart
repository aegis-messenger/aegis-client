import 'dart:io';

import 'android_design.dart';

import 'package:material_ui/material_ui.dart';

const accents = {
  'Sky': Color(0xff5288c1),
  'Jade': Color(0xff176954),
  'Olive': Color(0xff92b95b),
  'Ocean': Color(0xff288bc0),
  'Violet': Color(0xff896ccd),
  'Rose': Color(0xffc76386),
  'Amber': Color(0xffd98a2b),
  'Mint': Color(0xff2e9e83),
};

class AegisStyleExtension extends ThemeExtension<AegisStyleExtension> {
  final double bubbleRadius;
  final AegisAvatarShape avatarShape;
  final AegisIconPack iconPack;

  const AegisStyleExtension({
    this.bubbleRadius = 18,
    this.avatarShape = AegisAvatarShape.squircle,
    this.iconPack = AegisIconPack.materialRounded,
  });

  static AegisAvatarShape parseAvatarShape(String? value) => switch (value) {
    'circle' => AegisAvatarShape.circle,
    'roundedSquare' => AegisAvatarShape.roundedSquare,
    _ => AegisAvatarShape.squircle,
  };

  @override
  AegisStyleExtension copyWith({
    double? bubbleRadius,
    AegisAvatarShape? avatarShape,
    AegisIconPack? iconPack,
  }) => AegisStyleExtension(
    bubbleRadius: bubbleRadius ?? this.bubbleRadius,
    avatarShape: avatarShape ?? this.avatarShape,
    iconPack: iconPack ?? this.iconPack,
  );

  @override
  AegisStyleExtension lerp(ThemeExtension<AegisStyleExtension>? other, double t) {
    if (other is! AegisStyleExtension) return this;
    return AegisStyleExtension(
      bubbleRadius: bubbleRadius + (other.bubbleRadius - bubbleRadius) * t,
      avatarShape: t < 0.5 ? avatarShape : other.avatarShape,
      iconPack: t < 0.5 ? iconPack : other.iconPack,
    );
  }
}

enum AegisIconPack { materialRounded, solar, phosphor, minimalOutline }

enum AegisDensity { compact, comfortable, cozy }

enum AegisAvatarShape { circle, squircle, roundedSquare }

class AegisIcons {
  final AegisIconPack pack;
  const AegisIcons([this.pack = AegisIconPack.materialRounded]);

  IconData get chats => switch (pack) {
    AegisIconPack.materialRounded => Icons.chat_bubble_rounded,
    AegisIconPack.solar => Icons.forum_rounded,
    AegisIconPack.phosphor => Icons.chat_rounded,
    AegisIconPack.minimalOutline => Icons.chat_bubble_outline_rounded,
  };

  IconData get send => switch (pack) {
    AegisIconPack.materialRounded => Icons.send_rounded,
    AegisIconPack.solar => Icons.arrow_upward_rounded,
    AegisIconPack.phosphor => Icons.near_me_rounded,
    AegisIconPack.minimalOutline => Icons.send_outlined,
  };

  IconData get attach => switch (pack) {
    AegisIconPack.materialRounded => Icons.attach_file_rounded,
    AegisIconPack.solar => Icons.add_circle_outline_rounded,
    AegisIconPack.phosphor => Icons.link_rounded,
    AegisIconPack.minimalOutline => Icons.attach_file_outlined,
  };

  IconData get settings => switch (pack) {
    AegisIconPack.materialRounded => Icons.settings_rounded,
    AegisIconPack.solar => Icons.tune_rounded,
    AegisIconPack.phosphor => Icons.display_settings_rounded,
    AegisIconPack.minimalOutline => Icons.settings_outlined,
  };

  IconData get lockVerified => switch (pack) {
    AegisIconPack.materialRounded => Icons.verified_user_rounded,
    AegisIconPack.solar => Icons.shield_rounded,
    AegisIconPack.phosphor => Icons.lock_rounded,
    AegisIconPack.minimalOutline => Icons.verified_user_outlined,
  };

  static AegisIconPack parse(String? id) => switch (id) {
    'solar' => AegisIconPack.solar,
    'phosphor' => AegisIconPack.phosphor,
    'minimalOutline' => AegisIconPack.minimalOutline,
    _ => AegisIconPack.materialRounded,
  };
}

class AegisThemePreset {
  final String name;
  final String themeMode;
  final String accent;
  final bool amoled;
  final String iconPack;
  final double bubbleRadius;
  final String avatarShape;

  const AegisThemePreset({
    required this.name,
    this.themeMode = 'system',
    this.accent = 'Jade',
    this.amoled = false,
    this.iconPack = 'materialRounded',
    this.bubbleRadius = 18,
    this.avatarShape = 'circle',
  });

  Map<String, dynamic> toJson() => {
    'schema': 1,
    'name': name,
    'themeMode': themeMode,
    'accent': accent,
    'amoled': amoled,
    'iconPack': iconPack,
    'bubbleRadius': bubbleRadius,
    'avatarShape': avatarShape,
  };

  factory AegisThemePreset.fromJson(Map<String, dynamic> json) {
    if (json['schema'] != 1) {
      throw const FormatException('Unsupported .aegistheme schema version');
    }
    return AegisThemePreset(
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? json['name'] as String
          : 'Custom',
      themeMode: (json['themeMode'] as String?) ?? 'system',
      accent: accents.containsKey(json['accent'])
          ? json['accent'] as String
          : 'Jade',
      amoled: json['amoled'] == true,
      iconPack: (json['iconPack'] as String?) ?? 'materialRounded',
      bubbleRadius: ((json['bubbleRadius'] as num?) ?? 18)
          .toDouble()
          .clamp(6.0, 26.0),
      avatarShape: (json['avatarShape'] as String?) ?? 'circle',
    );
  }
}

ThemeData aegisTheme(
  Brightness brightness, [
  String accent = 'Jade',
  bool amoled = false,
  double bubbleRadius = 18,
  String avatarShape = 'squircle',
  String iconPack = 'materialRounded',
]) {
  final dark = brightness == Brightness.dark;
  final olive =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff92b95b),
        brightness: brightness,
      ).copyWith(
        surface: dark ? const Color(0xff101110) : const Color(0xfffaf9fd),
        surfaceContainer: dark
            ? const Color(0xff1c1e1b)
            : const Color(0xffefedf5),
        surfaceContainerHigh: dark
            ? const Color(0xff252823)
            : const Color(0xffeae8f0),
        primary: dark ? const Color(0xffb6db81) : const Color(0xff43671e),
        primaryContainer: dark
            ? const Color(0xff35432a)
            : const Color(0xffe1edcf),
        onPrimaryContainer: dark
            ? const Color(0xffe2f1d0)
            : const Color(0xff213615),
        tertiary: dark ? const Color(0xffa4e8d6) : const Color(0xff236b5c),
      );
  final scheme = accent == 'Olive'
      ? olive
      : ColorScheme.fromSeed(
          seedColor: accents[accent] ?? accents['Ocean']!,
          brightness: brightness,
        );
  final palette = dark && Platform.isAndroid && accent == 'Jade'
      ? AndroidDesign.apply(scheme)
      : accent == 'Jade'
      ? scheme.copyWith(
          surface: dark ? const Color(0xff172822) : const Color(0xfffffefc),
          onSurface: dark ? const Color(0xffedf7f0) : const Color(0xff172d25),
          surfaceContainerLow: dark
              ? const Color(0xff20342b)
              : const Color(0xffedf2e8),
          surfaceContainer: dark
              ? const Color(0xff273b31)
              : const Color(0xfff0f3ef),
          primary: dark ? const Color(0xff93dbb8) : const Color(0xff176954),
          onPrimary: dark ? const Color(0xff103525) : Colors.white,
          primaryContainer: dark
              ? const Color(0xff294e3e)
              : const Color(0xffd9f3dd),
          onPrimaryContainer: dark
              ? const Color(0xffe6f4ea)
              : const Color(0xff153728),
        )
      : accent == 'Sky'
      ? scheme.copyWith(
          surface: dark ? const Color(0xff0e1621) : const Color(0xfff4f7fb),
          onSurface: dark ? const Color(0xfff5f5f5) : const Color(0xff111827),
          surfaceContainerLow: dark
              ? const Color(0xff131c27)
              : const Color(0xffeaf0f6),
          surfaceContainer: dark
              ? const Color(0xff17212b)
              : const Color(0xffffffff),
          surfaceContainerHigh: dark
              ? const Color(0xff202b36)
              : const Color(0xffe6edf5),
          primary: dark ? const Color(0xff5288c1) : const Color(0xff3574b8),
          onPrimary: Colors.white,
          primaryContainer: dark
              ? const Color(0xff2b5278)
              : const Color(0xffdbeeff),
          onPrimaryContainer: dark
              ? const Color(0xfff5f8fc)
              : const Color(0xff102c46),
        )
      : accent == 'Ocean'
      ? scheme.copyWith(
          surface: dark ? const Color(0xff172431) : const Color(0xffffffff),
          onSurface: dark ? const Color(0xffedf4fa) : const Color(0xff172c3c),
          surfaceContainerLow: dark
              ? const Color(0xff101d29)
              : const Color(0xffe6f0f3),
          surfaceContainer: dark
              ? const Color(0xff213344)
              : const Color(0xffedf3f7),
          surfaceContainerHigh: dark
              ? const Color(0xff263a4b)
              : const Color(0xffe7eff4),
          primary: dark ? const Color(0xff76c9fa) : const Color(0xff086a9d),
          onPrimary: dark ? const Color(0xff07334c) : Colors.white,
          primaryContainer: dark
              ? const Color(0xff245273)
              : const Color(0xffd5ecfa),
          onPrimaryContainer: dark
              ? const Color(0xffe9f6ff)
              : const Color(0xff12364b),
        )
      : scheme;
  final resolved = dark && amoled
      ? palette.copyWith(
          surface: const Color(0xff000000),
          surfaceContainerLowest: const Color(0xff000000),
          surfaceContainerLow: const Color(0xff0a0b0d),
          surfaceContainer: const Color(0xff111317),
          surfaceContainerHigh: const Color(0xff181b20),
          surfaceContainerHighest: const Color(0xff20242b),
        )
      : palette;
  return ThemeData(
    useMaterial3: true,
    colorScheme: resolved,
    scaffoldBackgroundColor: resolved.surface,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: resolved.surface,
      foregroundColor: resolved.onSurface,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    dividerColor: resolved.outlineVariant.withValues(alpha: .5),
    extensions: [
      AegisStyleExtension(
        bubbleRadius: bubbleRadius,
        avatarShape: AegisStyleExtension.parseAvatarShape(avatarShape),
        iconPack: AegisIcons.parse(iconPack),
      ),
    ],
  );
}

class AegisMark extends StatelessWidget {
  final double size;
  const AegisMark({super.key, this.size = 34});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: size,
      child: FittedBox(
        child: SizedBox(
          width: 44,
          height: 38,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: Icon(
                  Icons.chat_bubble_rounded,
                  size: 32,
                  color: colors.primary,
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Icon(
                  Icons.chat_bubble_rounded,
                  size: 24,
                  color: Color.lerp(colors.primary, colors.surface, .45),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatAvatar extends StatelessWidget {
  final String name, id;
  final double radius;
  const ChatAvatar(this.name, this.id, {super.key, this.radius = 24});
  @override
  Widget build(BuildContext context) {
    const tones = [
      Color(0xff625a98),
      Color(0xff326e78),
      Color(0xff896447),
      Color(0xff4b715e),
      Color(0xff885c78),
    ];
    final shade =
        tones[id.codeUnits.fold<int>(0, (v, c) => v + c) % tones.length];
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2);
    final avatarStyle =
        Theme.of(context).extension<AegisStyleExtension>()?.avatarShape ??
        AegisAvatarShape.squircle;
    final ShapeBorder borderShape = switch (avatarStyle) {
      AegisAvatarShape.circle => const CircleBorder(),
      AegisAvatarShape.roundedSquare => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius * 0.55),
      ),
      AegisAvatarShape.squircle => ContinuousRectangleBorder(
        borderRadius: BorderRadius.circular(radius * 1.15),
      ),
    };
    return ExcludeSemantics(
      child: Container(
        width: radius * 2,
        height: radius * 2,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          shape: borderShape,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(shade, Colors.white, .13)!, shade],
          ),
        ),
        child: Text(
          words.map((w) => w.characters.first.toUpperCase()).join(),
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: radius * .77,
          ),
        ),
      ),
    );
  }
}

class ChatBackdrop extends StatelessWidget {
  final Widget child;
  const ChatBackdrop({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (AndroidDesign.active(context)) {
      return ColoredBox(color: AndroidDesign.background, child: child);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.surfaceContainerLow,
            Color.lerp(colors.surfaceContainerLow, colors.primary, .09)!,
          ],
        ),
      ),
      child: CustomPaint(
        painter: _ChatPattern(colors.primary.withValues(alpha: .085)),
        child: child,
      ),
    );
  }
}

class _ChatPattern extends CustomPainter {
  final Color ink;
  const _ChatPattern(this.ink);
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final leaf = Path()
      ..moveTo(0, 14)
      ..quadraticBezierTo(-6, 1, 13, -8)
      ..quadraticBezierTo(16, 7, 0, 14)
      ..lineTo(9, -1);
    final cup = Path()
      ..moveTo(-8, -4)
      ..lineTo(8, -4)
      ..quadraticBezierTo(8, 10, 0, 10)
      ..quadraticBezierTo(-8, 10, -8, -4)
      ..moveTo(8, -2)
      ..cubicTo(18, -4, 17, 7, 7, 6)
      ..moveTo(-10, 14)
      ..lineTo(10, 14);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var y = 0; y * 88 < size.height + 88; y++) {
      for (var x = 0; x * 106 < size.width + 106; x++) {
        canvas.save();
        canvas.translate(24 + x * 106.0 + (y.isOdd ? 42 : 0), 26 + y * 88.0);
        canvas.rotate((x + y).isOdd ? .19 : -.25);
        canvas.drawPath((x + y).isOdd ? cup : leaf, pen);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChatPattern old) => old.ink != ink;
}
