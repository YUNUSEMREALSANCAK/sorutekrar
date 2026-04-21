import 'package:flutter/material.dart';

import '../services/theme_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  ThemeMode get _current => ThemeController.instance.value;

  Future<void> _setMode(ThemeMode mode) async {
    await ThemeController.instance.setMode(mode);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // ── Görünüm ──────────────────────────────────────────────────────
          _SectionHeader(label: 'Görünüm'),
          const SizedBox(height: 8),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tema',
                    style: tt.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Uygulamanın renk temasını seç.',
                    style: tt.bodySmall?.copyWith(color: cs.outline),
                  ),
                  const SizedBox(height: 16),

                  // ── Tema seçim kartları ──────────────────────────
                  Row(
                    children: [
                      _ThemeTile(
                        label: 'Açık',
                        icon: Icons.light_mode_rounded,
                        mode: ThemeMode.light,
                        selected: _current == ThemeMode.light,
                        onTap: () => _setMode(ThemeMode.light),
                      ),
                      const SizedBox(width: 10),
                      _ThemeTile(
                        label: 'Koyu',
                        icon: Icons.dark_mode_rounded,
                        mode: ThemeMode.dark,
                        selected: _current == ThemeMode.dark,
                        onTap: () => _setMode(ThemeMode.dark),
                      ),
                      const SizedBox(width: 10),
                      _ThemeTile(
                        label: 'Sistem',
                        icon: Icons.phone_android_rounded,
                        mode: ThemeMode.system,
                        selected: _current == ThemeMode.system,
                        onTap: () => _setMode(ThemeMode.system),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // ── Hakkında ────────────────────────────────────────────────────
          _SectionHeader(label: 'Hakkında'),
          const SizedBox(height: 8),

          Card(
            child: Column(
              children: [
                _InfoTile(
                  icon: Icons.school_rounded,
                  iconColor: cs.primary,
                  title: 'Soru Tekrarı',
                  subtitle: 'Yanlış sorularını kategorilere ekle ve tekrar et.',
                ),
                Divider(
                  height: 1,
                  color: cs.outlineVariant.withValues(alpha: 0.4),
                  indent: 56,
                ),
                _InfoTile(
                  icon: Icons.info_outline_rounded,
                  iconColor: cs.outline,
                  title: 'Sürüm',
                  subtitle: '1.0.0',
                ),
                Divider(
                  height: 1,
                  color: cs.outlineVariant.withValues(alpha: 0.4),
                  indent: 56,
                ),
                _InfoTile(
                  icon: Icons.storage_rounded,
                  iconColor: cs.outline,
                  title: 'Depolama',
                  subtitle: 'Tüm veriler yalnızca bu cihazda saklanır.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 4),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.label,
    required this.icon,
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final ThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: selected ? cs.primaryContainer : cs.surfaceContainerHighest,
            border: Border.all(
              color: selected ? cs.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 26,
                color: selected ? cs.primary : cs.onSurfaceVariant,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight:
                      selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? cs.primary : cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? cs.primary : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
