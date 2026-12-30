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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        if (leading != null) ...[
          leading!,
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: TronTheme.titleColor(context),
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.16)
                      : const Color(0xFFDADEE6),
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: 12,
                  color: TronTheme.infoColor(context),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class TronFilterChip extends StatelessWidget {
  const TronFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? TronColors.primary.withValues(alpha: isDark ? 0.22 : 0.13)
                : (isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : TronColors.pageBgLight),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? TronColors.primary
                  : TronTheme.borderColor(context),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: selected
                  ? TronColors.primary
                  : TronTheme.subtitleColor(context),
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
      ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: TronColors.primary.withValues(
                  alpha: isDark ? 0.14 : 0.09,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 30,
                color: TronColors.primary.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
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
                  shape: const StadiumBorder(),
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

/// 仿原版畅课 `home-action__squareAction` 渐变主操作按钮（扫码 / 签到）。
class TronGradientActionTile extends StatelessWidget {
  const TronGradientActionTile({
    super.key,
    required this.gradient,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeText,
  });

  final LinearGradient gradient;
  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(8),
              child: Ink(
                height: 68,
                decoration: BoxDecoration(
                  gradient: gradient,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    icon,
                    const SizedBox(width: 8),
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: -15,
            left: -15,
            child: IgnorePointer(
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.22),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -15,
            bottom: -15,
            child: IgnorePointer(
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.45),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (badgeText != null && badgeText!.isNotEmpty)
            Positioned(
              top: 6,
              right: 6,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeText!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 仿原版畅课 `home-action__circleAction` 圆形渐变快捷入口。
class TronCircleActionItem extends StatelessWidget {
  const TronCircleActionItem({
    super.key,
    required this.icon,
    required this.label,
    required this.gradient,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final LinearGradient gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipOval(
              child: SizedBox(
                width: 48,
                height: 48,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        gradient: gradient,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Positioned(
                      right: 18,
                      bottom: 24,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withValues(alpha: 0.24),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      top: 26,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withValues(alpha: 0.36),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Icon(icon, color: Colors.white, size: 22),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: TronTheme.subtitleColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 课程封面：优先加载真实网络封面，回退至原版畅课默认封面图，再回退渐变占位。
class TronCourseCover extends StatelessWidget {
  const TronCourseCover({
    super.key,
    required this.courseId,
    required this.coverUrl,
    this.width,
    this.height,
    this.borderRadius = BorderRadius.zero,
  });

  final int courseId;
  final String coverUrl;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;

  Widget _buildGradientFallback() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: TronColors.courseGradientFor(courseId),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.menu_book_rounded,
        color: Colors.white,
        size: 28,
      ),
    );
  }

  Widget _buildAssetFallback(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final assetPath = isDark
        ? 'assets/tronclass_web/img/course-cover-dark.3667a516.png'
        : 'assets/tronclass_web/img/course-cover-light.deb6fec5.png';
    return Image.asset(
      assetPath,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _buildGradientFallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = coverUrl.startsWith('http')
        ? Image.network(
            coverUrl,
            width: width,
            height: height,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildAssetFallback(context),
          )
        : _buildAssetFallback(context);

    if (borderRadius == BorderRadius.zero) {
      return SizedBox(width: width, height: height, child: content);
    }
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(width: width, height: height, child: content),
    );
  }
}
