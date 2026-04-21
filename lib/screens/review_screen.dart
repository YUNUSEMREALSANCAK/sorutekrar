import 'dart:io';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/image_storage.dart';

// Arka plan renkleri — tam siyah yerine koyu lacivert
const _kBg = Color(0xFF0F1117);
const _kBar = Color(0xFF191C26);
const _kBarBorder = Color(0xFF2A2D3A);

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({
    super.key,
    required this.photos,
    required this.categoryNameForPhoto,
    this.title = 'Tekrar',
    this.initialIndex = 0,
  });

  final List<PhotoEntry> photos;
  final String Function(PhotoEntry p) categoryNameForPhoto;
  final String title;
  final int initialIndex;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final PageController _pageController;
  late int _index;
  late final Map<int, bool> _savedMap;

  @override
  void initState() {
    super.initState();
    final max = widget.photos.isEmpty ? 0 : widget.photos.length - 1;
    final start = widget.initialIndex.clamp(0, max);
    _index = start;
    _pageController = PageController(initialPage: start);
    _savedMap = {for (final p in widget.photos) p.id: p.isSaved};
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _toggleSave(PhotoEntry photo) async {
    final newVal = !(_savedMap[photo.id] ?? false);
    await DatabaseService.instance.toggleSaved(photo.id, saved: newVal);
    if (mounted) setState(() => _savedMap[photo.id] = newVal);
  }

  void _goTo(int i) {
    _pageController.animateToPage(
      i,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.photos;
    if (list.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(child: Text('Bu listede fotoğraf yok.')),
      );
    }

    final currentPhoto = list[_index];
    final isSaved = _savedMap[currentPhoto.id] ?? false;
    final progress = (_index + 1) / list.length;
    final canPrev = _index > 0;
    final canNext = _index < list.length - 1;
    final isLast = _index == list.length - 1;

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kBar,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        // İlerleme çubuğu AppBar alt kenarında
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(_index),
            tween: Tween(begin: (_index) / list.length, end: progress),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
            builder: (_, v, __) => LinearProgressIndicator(
              value: v,
              backgroundColor: Colors.white.withValues(alpha: 0.1),
              valueColor: const AlwaysStoppedAnimation(Color(0xFF4A90E2)),
              minHeight: 3,
            ),
          ),
        ),
        actions: [
          // Bookmark
          IconButton(
            tooltip: isSaved ? 'Kaydedilenlerden çıkar' : 'Kaydet',
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, anim) =>
                  ScaleTransition(scale: anim, child: child),
              child: Icon(
                isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                key: ValueKey(isSaved),
                color: isSaved ? const Color(0xFFFFB300) : Colors.white70,
                size: 26,
              ),
            ),
            onPressed: () => _toggleSave(currentPhoto),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // ── Fotoğraf alanı ─────────────────────────────────────────────
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: list.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final path =
                    ImageStorage.instance.pathForFileName(list[i].fileName);
                return InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 5.0,
                  child: Center(
                    child: Image.file(
                      File(path),
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      errorBuilder: (_, __, ___) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white.withValues(alpha: 0.25),
                            size: 64,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Fotoğraf yüklenemedi',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.4),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // ── Alt navigasyon paneli ──────────────────────────────────────
          Container(
            decoration: const BoxDecoration(
              color: _kBar,
              border: Border(
                top: BorderSide(color: _kBarBorder),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ── Ders adı + sayaç ──────────────────────────────
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.categoryNameForPhoto(currentPhoto),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.55),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: Text(
                            '${_index + 1} / ${list.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // ── Önceki / Sonraki butonları ────────────────────
                    Row(
                      children: [
                        // Önceki
                        Expanded(
                          child: _NavButton(
                            icon: Icons.arrow_back_rounded,
                            label: 'Önceki',
                            enabled: canPrev,
                            onTap: canPrev ? () => _goTo(_index - 1) : null,
                            iconOnLeft: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Sonraki / Bitir
                        Expanded(
                          child: _NavButton(
                            icon: isLast
                                ? Icons.check_circle_outline_rounded
                                : Icons.arrow_forward_rounded,
                            label: isLast ? 'Tamamlandı' : 'Sonraki',
                            enabled: true,
                            onTap: isLast
                                ? () => Navigator.of(context).pop()
                                : () => _goTo(_index + 1),
                            iconOnLeft: false,
                            isPrimary: isLast || canNext,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    required this.iconOnLeft,
    this.isPrimary = false,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback? onTap;
  final bool iconOnLeft;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(12);

    if (isPrimary) {
      // Dolgu buton (Sonraki / Tamamlandı)
      return SizedBox(
        height: 46,
        child: FilledButton.icon(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF4A90E2),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(borderRadius: borderRadius),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          icon: Icon(icon, size: 18),
          label: Text(label),
          iconAlignment:
              iconOnLeft ? IconAlignment.start : IconAlignment.end,
        ),
      );
    }

    // Outlined buton (Önceki)
    return SizedBox(
      height: 46,
      child: OutlinedButton.icon(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: enabled ? Colors.white70 : Colors.white24,
          side: BorderSide(
            color: enabled
                ? Colors.white.withValues(alpha: 0.25)
                : Colors.white.withValues(alpha: 0.08),
          ),
          minimumSize: const Size.fromHeight(46),
          shape: RoundedRectangleBorder(borderRadius: borderRadius),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
        ),
        icon: Icon(icon, size: 18),
        label: Text(label),
        iconAlignment: iconOnLeft ? IconAlignment.start : IconAlignment.end,
      ),
    );
  }
}
