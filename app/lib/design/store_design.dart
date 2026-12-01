import 'package:material_ui/material_ui.dart';

/// Shared retail tokens keep customer journeys and integration tools coherent.
/// Bundle OFL-licensed fonts so rendering does not depend on a font CDN.
abstract final class EditDesign {
  static const ink = Color(0xFF203D35);
  static const muted = Color(0xFF6F756F);
  static const paper = Color(0xFFFAF9F6);
  static const line = Color(0xFFE4E6DF);
  static const sage = Color(0xFFEDF1E9);

  static ThemeData get theme {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Edit Sans',
      colorScheme: ColorScheme.fromSeed(
        seedColor: ink,
        primary: ink,
        secondary: const Color(0xFF94684E),
        surface: Colors.white,
      ),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primaryContainer: sage,
        onPrimaryContainer: ink,
        secondaryContainer: const Color(0xFFE8EDE4),
        onSecondaryContainer: ink,
      ),
      scaffoldBackgroundColor: paper,
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
      dividerTheme: const DividerThemeData(
        color: line,
        thickness: 1,
        space: 32,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 76,
        titleTextStyle: TextStyle(
          fontFamily: 'Edit Sans',
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
        shape: Border(bottom: BorderSide(color: line)),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        labelStyle: const TextStyle(color: muted, fontSize: 14),
        hintStyle: const TextStyle(color: muted, fontSize: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ink, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(44, 46),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          shape: shape,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 46),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          side: const BorderSide(color: line),
          shape: shape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Colors.white,
        selectedColor: sage,
        side: const BorderSide(color: line),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        labelStyle: const TextStyle(fontSize: 13, color: ink),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: ink,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        titleTextStyle: TextStyle(
          fontFamily: 'Edit Sans',
          color: ink,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: 'Edit Sans',
          color: muted,
          fontSize: 13,
          height: 1.5,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class PageIntro extends StatelessWidget {
  const PageIntro({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.description,
    this.icon = Icons.spa_outlined,
  });
  final String eyebrow, title, description;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 28),
    padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 24 : 36),
    decoration: BoxDecoration(
      color: EditDesign.sage,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: EditDesign.line),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                  color: EditDesign.muted,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Edit Serif',
                  fontSize: MediaQuery.sizeOf(context).width < 600 ? 32 : 40,
                  height: 1.15,
                  letterSpacing: -1,
                  color: EditDesign.ink,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                description,
                style: const TextStyle(
                  color: EditDesign.muted,
                  height: 1.6,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        if (MediaQuery.sizeOf(context).width > 700) ...[
          const SizedBox(width: 30),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .7),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 34, color: EditDesign.ink),
          ),
        ],
      ],
    ),
  );
}

/// Read-only state is a label, never a chip that appears selectable.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.status});
  final String label, status;
  @override
  Widget build(BuildContext context) {
    final waiting = [
      'pending',
      'processing',
      'requested',
      'open',
    ].contains(status);
    final negative = [
      'cancelled',
      'failed',
      'refunded',
      'error',
    ].contains(status);
    final color = negative
        ? const Color(0xFF9B5348)
        : waiting
        ? const Color(0xFF8A6A30)
        : EditDesign.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 6, color: color),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MetricStrip extends StatelessWidget {
  const MetricStrip({super.key, required this.values});
  final Map<String, String> values;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final columns = c.maxWidth > 600 ? values.length : 1;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final entry in values.entries)
            Container(
              width: (c.maxWidth - 12 * (columns - 1)) / columns,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: EditDesign.line),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.key,
                    style: const TextStyle(
                      fontSize: 12,
                      color: EditDesign.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      entry.value,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class AdaptiveCards extends StatelessWidget {
  const AdaptiveCards({super.key, required this.children, this.minWidth = 260});
  final List<Widget> children;
  final double minWidth;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final columns = ((c.maxWidth + 16) / (minWidth + 16)).floor().clamp(1, 4);
      final width = (c.maxWidth - (columns - 1) * 16) / columns;
      return Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class CheckoutSteps extends StatelessWidget {
  const CheckoutSteps({super.key, this.active = 0});
  final int active;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const Expanded(child: Divider(indent: 8, endIndent: 8)),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: i <= active ? EditDesign.ink : EditDesign.sage,
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    fontSize: 11,
                    color: i <= active ? Colors.white : EditDesign.muted,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                ['Delivery', 'Review', 'Payment'][i],
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: i == active ? FontWeight.w700 : FontWeight.w400,
                  color: EditDesign.muted,
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

/// The delivery form and order summary stack on phones and sit side by side
/// on desktop. DOM/reading order remains delivery, summary, then confirmation.
class CheckoutColumns extends StatelessWidget {
  const CheckoutColumns({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => c.maxWidth < 820
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(children: children.take(2).toList()),
              ),
              const SizedBox(width: 24),
              Expanded(
                flex: 5,
                child: Column(children: children.skip(2).toList()),
              ),
            ],
          ),
  );
}

/// Subtle desktop feedback without changing touch targets or navigation.
class HoverSurface extends StatefulWidget {
  const HoverSurface({super.key, required this.child});
  final Widget child;
  @override
  State<HoverSurface> createState() => _HoverSurfaceState();
}

class _HoverSurfaceState extends State<HoverSurface> {
  bool hovered = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => hovered = true),
    onExit: (_) => setState(() => hovered = false),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(0, hovered ? -4 : 0, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: EditDesign.line),
        boxShadow: [
          BoxShadow(
            color: EditDesign.ink.withValues(alpha: hovered ? .09 : .02),
            blurRadius: hovered ? 24 : 8,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: widget.child,
    ),
  );
}

/// Compact on phones and an organised navigation card on larger screens.
class EditNavigation extends StatelessWidget {
  const EditNavigation({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    required this.title,
    this.trailing,
  });
  final Map<String, String> items;
  final String selected, title;
  final ValueChanged<String> onSelected;
  final Widget? trailing;
  static IconData iconFor(String key) => switch (key.toLowerCase()) {
    'profile' => Icons.person_outline,
    'orders' => Icons.receipt_long_outlined,
    'addresses' => Icons.location_on_outlined,
    'wishlist' => Icons.favorite_border,
    'club' || 'rewards' => Icons.stars_outlined,
    'wallet' || 'wallet tools' => Icons.account_balance_wallet_outlined,
    'notifications' => Icons.notifications_outlined,
    'support' || 'community' => Icons.forum_outlined,
    'content' => Icons.article_outlined,
    'files' => Icons.folder_outlined,
    'security' => Icons.shield_outlined,
    'social accounts' => Icons.people_outline,
    'webhooks' || 'live connections' => Icons.hub_outlined,
    'feature flags' => Icons.toggle_on_outlined,
    'audit' => Icons.history_outlined,
    'shop management' => Icons.storefront_outlined,
    _ => Icons.tune_outlined,
  };
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    if (!wide) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey('navigation-$selected'),
                initialValue: selected,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: title,
                  prefixIcon: Icon(iconFor(selected), size: 18),
                ),
                items: [
                  for (final item in items.entries)
                    DropdownMenuItem(
                      value: item.key,
                      child: Text(item.value, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onSelected(value);
                },
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      );
    }
    return Container(
      width: 224,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: EditDesign.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
            child: Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 1.8,
                fontWeight: FontWeight.w700,
                color: EditDesign.muted,
              ),
            ),
          ),
          for (final item in items.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Material(
                color: item.key == selected
                    ? EditDesign.sage
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onSelected(item.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          iconFor(item.key),
                          size: 18,
                          color: item.key == selected
                              ? EditDesign.ink
                              : EditDesign.muted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.value,
                            style: TextStyle(
                              fontSize: 13,
                              color: item.key == selected
                                  ? EditDesign.ink
                                  : EditDesign.muted,
                              fontWeight: item.key == selected
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (item.key == selected)
                          const Icon(Icons.chevron_right, size: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (trailing != null) ...[const Divider(), trailing!],
        ],
      ),
    );
  }
}
