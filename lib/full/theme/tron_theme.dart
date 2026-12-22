import 'package:flutter/material.dart';

/// 畅课 TronClass 官方色系与通用 UI 组件（色值取自 apk-c `app.0f4130aa.css`）。
class TronColors {
  TronColors._();

  static const Color primary = Color(0xFF00BBBD);
  static const Color primaryAccent = Color(0xFF20BEC8);
  static const Color gradientStart = Color(0xFF00D4D6);
  static const Color gradientEnd = Color(0xFF00A8B5);
  static const Color headerDeep = Color(0xFF0784A0);

  static const Color title = Color(0xFF232429);
  static const Color subtitle = Color(0xFF4D525C);
  static const Color info = Color(0xFF6C717D);
  static const Color placeholder = Color(0xFFB1B5BF);
  static const Color border = Color(0xFFECEEF2);
  static const Color borderNormal = Color(0xFFDBDEE6);

  static const Color pageBgLight = Color(0xFFF5F7FA);
  static const Color pageBgDark = Color(0xFF121518);
  static const Color cardDark = Color(0xFF1B2024);

  static const Color success = Color(0xFF23AC39);
  static const Color apple = Color(0xFF59BE30);
  static const Color warning = Color(0xFFFFA700);
  static const Color orangeTag = Color(0xFFE59600);
  static const Color danger = Color(0xFFFF525D);
  static const Color score = Color(0xFFF46E52);
  static const Color sky = Color(0xFF4892F6);
  static const Color purple = Color(0xFF7478F3);
  static const Color clickable = Color(0xFF5878B4);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [gradientStart, gradientEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient courseFallbacks0 = LinearGradient(
    colors: [Color(0xFF00BBBD), Color(0xFF0EB0D4)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const List<List<Color>> coursePalette = [
    [Color(0xFF00BBBD), Color(0xFF0EB0D4)],
    [Color(0xFF4892F6), Color(0xFF6B7CFF)],
    [Color(0xFF59BE30), Color(0xFF23AC39)],
    [Color(0xFF7478F3), Color(0xFF9C7CF8)],
    [Color(0xFFFB983C), Color(0xFFF46E52)],
    [Color(0xFF00A8B5), Color(0xFF0784A0)],
  ];

  static LinearGradient courseGradientFor(int courseId) {
    final pair = coursePalette[courseId.abs() % coursePalette.length];
    return LinearGradient(
      colors: pair,
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }
}

class TronTheme {
  TronTheme._();

  static ThemeData build(BuildContext context) {
    final raw = Theme.of(context);
    final isDark = raw.brightness == Brightness.dark;
    final colorScheme = raw.colorScheme.copyWith(
      primary: TronColors.primary,
      onPrimary: Colors.white,
      secondary: TronColors.primaryAccent,
      surface: isDark ? TronColors.cardDark : Colors.white,
      surfaceContainerLowest: isDark ? TronColors.cardDark : Colors.white,
    );
    return raw.copyWith(
      colorScheme: colorScheme,
      scaffoldBackgroundColor:
          isDark ? TronColors.pageBgDark : TronColors.pageBgLight,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? TronColors.cardDark : Colors.white,
        foregroundColor: isDark ? Colors.white : TronColors.title,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white : TronColors.title,
        ),
      ),
      cardTheme: CardThemeData(
        color: isDark ? TronColors.cardDark : Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : TronColors.border,
          ),
        ),
      ),
      dividerColor: isDark
          ? Colors.white.withValues(alpha: 0.08)
          : TronColors.border,
    );
  }

  static Color cardColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? TronColors.cardDark
          : Colors.white;

  static Color titleColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Colors.white
          : TronColors.title;

  static Color subtitleColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Colors.white70
          : TronColors.subtitle;

  static Color infoColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Colors.white54
          : TronColors.info;

  static Color borderColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Colors.white.withValues(alpha: 0.08)
          : TronColors.border;
}

class TronCard extends StatelessWidget {
  const TronCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.onTap,
    this.radius = 12,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final box = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: TronTheme.cardColor(context),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: TronTheme.borderColor(context)),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
    return box;
  }
}

class TronTag extends StatelessWidget {
  const TronTag({
    super.key,
    required this.label,
    required this.color,
    this.filled = false,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: filled ? Colors.white : color,
        ),
      ),
    );
  }
}

class TronSectionHeader extends StatelessWidget {
  const TronSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.leading,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (leading != null) ...[
          leading!,
          const SizedBox(width: 6),
        ] else ...[
          Container(
            width: 3.5,
            height: 15,
            decoration: BoxDecoration(
              color: TronColors.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: TronTheme.titleColor(context),
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: TronColors.primary,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: TronColors.primary,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class TronEmptyView extends StatelessWidget {
  const TronEmptyView({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: TronColors.placeholder),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: TronTheme.infoColor(context),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: TronColors.primary.withValues(alpha: 0.12),
                  foregroundColor: TronColors.primary,
                ),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class TronErrorView extends StatelessWidget {
  const TronErrorView({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel = '重试',
  });

  final String message;
  final VoidCallback onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 46,
              color: TronColors.danger,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: TronTheme.subtitleColor(context),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: TronColors.primary,
                foregroundColor: Colors.white,
              ),
              child: Text(retryLabel),
            ),
          ],
        ),
      ),
    );
  }
}
