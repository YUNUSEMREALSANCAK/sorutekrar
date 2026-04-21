import 'dart:math';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import 'review_screen.dart';

const int _kSavedId = -1;

class ReviewTabScreen extends StatefulWidget {
  const ReviewTabScreen({super.key});

  @override
  State<ReviewTabScreen> createState() => _ReviewTabScreenState();
}

class _ReviewTabScreenState extends State<ReviewTabScreen> {
  List<Category> _categories = [];
  Map<int, int> _counts = {};
  int _savedCount = 0;
  final Set<int> _selected = {};
  bool _shuffle = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final cats = await DatabaseService.instance.getCategories();
    final counts = <int, int>{};
    for (final c in cats) {
      counts[c.id] = await DatabaseService.instance.countPhotosInCategory(c.id);
    }
    final saved = await DatabaseService.instance.countSavedPhotos();
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _counts = counts;
      _savedCount = saved;
      for (final c in cats) {
        if (counts[c.id]! > 0) _selected.add(c.id);
      }
      if (saved > 0) _selected.add(_kSavedId);
      _loading = false;
    });
  }

  Future<void> _refresh() async {
    final cats = await DatabaseService.instance.getCategories();
    final counts = <int, int>{};
    for (final c in cats) {
      counts[c.id] = await DatabaseService.instance.countPhotosInCategory(c.id);
    }
    final saved = await DatabaseService.instance.countSavedPhotos();
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _counts = counts;
      _savedCount = saved;
      _selected.removeWhere((id) {
        if (id == _kSavedId) return saved == 0;
        return (counts[id] ?? 0) == 0;
      });
    });
  }

  bool get _allSelected {
    final hasSaved = _savedCount > 0;
    final withPhotos = _categories.where((c) => (_counts[c.id] ?? 0) > 0);
    if (!hasSaved && withPhotos.isEmpty) return false;
    final allCats = withPhotos.every((c) => _selected.contains(c.id));
    final savedOk = !hasSaved || _selected.contains(_kSavedId);
    return allCats && savedOk;
  }

  void _toggleAll() {
    setState(() {
      if (_allSelected) {
        _selected.clear();
      } else {
        for (final c in _categories) {
          if ((_counts[c.id] ?? 0) > 0) _selected.add(c.id);
        }
        if (_savedCount > 0) _selected.add(_kSavedId);
      }
    });
  }

  int get _selectedPhotoCount {
    var total = 0;
    for (final id in _selected) {
      total += id == _kSavedId ? _savedCount : (_counts[id] ?? 0);
    }
    return total;
  }

  Future<void> _start() async {
    if (_selected.isEmpty) return;

    final photos = <PhotoEntry>[];
    final catNames = <int, String>{
      for (final c in _categories) c.id: c.name,
      _kSavedId: 'Kayıtlı Sorular',
    };

    for (final cat in _categories) {
      if (!_selected.contains(cat.id)) continue;
      photos.addAll(await DatabaseService.instance.photosForCategory(cat.id));
    }

    if (_selected.contains(_kSavedId)) {
      final saved = await DatabaseService.instance.savedPhotos();
      final existing = {for (final p in photos) p.id};
      for (final p in saved) {
        if (!existing.contains(p.id)) photos.add(p);
      }
    }

    if (photos.isEmpty || !mounted) return;

    if (_shuffle) {
      photos.shuffle(Random(DateTime.now().microsecondsSinceEpoch));
    }

    final selectedCatIds = Set<int>.from(_selected);
    final title = selectedCatIds.length == 1
        ? catNames[selectedCatIds.first] ?? 'Tekrar'
        : 'Karışık Tekrar';

    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewScreen(
          title: title,
          photos: photos,
          categoryNameForPhoto: (p) => catNames[p.categoryId] ?? '—',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final hasAny = _savedCount > 0 ||
        _categories.any((c) => (_counts[c.id] ?? 0) > 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tekrar'),
        actions: [
          if (!_loading && hasAny)
            TextButton(
              onPressed: _toggleAll,
              child: Text(
                _allSelected ? 'Temizle' : 'Tümünü Seç',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refresh,
            tooltip: 'Yenile',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !hasAny
          ? _EmptyReview(cs: cs)
          : Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      children: [
                        // ── Açıklama ────────────────────────────────
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(
                            'Hangi dersleri tekrar etmek istiyorsun?',
                            style: tt.labelLarge
                                ?.copyWith(color: cs.outline),
                          ),
                        ),

                        // ── Kayıtlı Sorular ──────────────────────────
                        if (_savedCount > 0) ...[
                          _SelectionTile(
                            id: _kSavedId,
                            title: 'Kayıtlı Sorular',
                            count: _savedCount,
                            isSpecial: true,
                            isSelected: _selected.contains(_kSavedId),
                            onToggle: (v) => setState(() {
                              if (v) {
                                _selected.add(_kSavedId);
                              } else {
                                _selected.remove(_kSavedId);
                              }
                            }),
                          ),
                          const SizedBox(height: 8),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Dersler',
                              style: tt.labelLarge
                                  ?.copyWith(color: cs.outline),
                            ),
                          ),
                        ],

                        // ── Normal kategoriler ───────────────────────
                        ...List.generate(_categories.length, (i) {
                          final cat = _categories[i];
                          final count = _counts[cat.id] ?? 0;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _SelectionTile(
                              id: cat.id,
                              title: cat.name,
                              count: count,
                              isSpecial: false,
                              isSelected: _selected.contains(cat.id),
                              onToggle: count > 0
                                  ? (v) => setState(() {
                                        if (v) {
                                          _selected.add(cat.id);
                                        } else {
                                          _selected.remove(cat.id);
                                        }
                                      })
                                  : null,
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                _StartPanel(
                  shuffle: _shuffle,
                  onShuffleChanged: (v) => setState(() => _shuffle = v),
                  photoCount: _selectedPhotoCount,
                  isAnySelected: _selected.isNotEmpty,
                  onStart: _start,
                ),
              ],
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _EmptyReview extends StatelessWidget {
  const _EmptyReview({required this.cs});
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.quiz_outlined, size: 40, color: cs.primary),
            ),
            const SizedBox(height: 24),
            Text(
              'Soru yok',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              '"Dersler" sekmesinden ders oluştur\nve fotoğraf ekle.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.outline, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectionTile extends StatelessWidget {
  const _SelectionTile({
    required this.id,
    required this.title,
    required this.count,
    required this.isSpecial,
    required this.isSelected,
    required this.onToggle,
  });

  final int id;
  final String title;
  final int count;
  final bool isSpecial;
  final bool isSelected;
  final ValueChanged<bool>? onToggle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = onToggle != null && count > 0;

    final selectedColor =
        isSpecial ? const Color(0xFFFF8F00) : cs.primary;
    final selectedBg = isSpecial
        ? const Color(0xFFFF8F00).withValues(alpha: 0.1)
        : cs.primary.withValues(alpha: 0.08);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: isSelected ? selectedBg : cs.surfaceContainerLowest,
        border: Border.all(
          color: isSelected
              ? selectedColor.withValues(alpha: 0.6)
              : cs.outlineVariant.withValues(alpha: 0.6),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: enabled ? () => onToggle!(!isSelected) : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              // ── Checkbox icon ───────────────────────────────
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: isSelected ? selectedColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isSelected
                        ? selectedColor
                        : enabled
                            ? cs.outline
                            : cs.outlineVariant,
                    width: 2,
                  ),
                ),
                child: isSelected
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 12),

              // ── Title ────────────────────────────────────────
              if (isSpecial)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    Icons.bookmark_rounded,
                    size: 16,
                    color: enabled
                        ? const Color(0xFFFF8F00)
                        : cs.outlineVariant,
                  ),
                ),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight:
                        isSpecial ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 15,
                    color: enabled ? cs.onSurface : cs.outline,
                  ),
                ),
              ),

              // ── Count badge ──────────────────────────────────
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isSelected
                      ? selectedColor.withValues(alpha: 0.15)
                      : cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  count > 0 ? '$count soru' : 'Boş',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? selectedColor
                        : enabled
                            ? cs.onSurfaceVariant
                            : cs.outline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StartPanel extends StatelessWidget {
  const _StartPanel({
    required this.shuffle,
    required this.onShuffleChanged,
    required this.photoCount,
    required this.isAnySelected,
    required this.onStart,
  });

  final bool shuffle;
  final ValueChanged<bool> onShuffleChanged;
  final int photoCount;
  final bool isAnySelected;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(
          top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)),
        ),
        boxShadow: [
          BoxShadow(
            color: cs.shadow.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Shuffle toggle ──────────────────────────────
              GestureDetector(
                onTap: () => onShuffleChanged(!shuffle),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: shuffle
                        ? cs.primaryContainer.withValues(alpha: 0.5)
                        : cs.surfaceContainerHighest,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.shuffle_rounded,
                        size: 20,
                        color: shuffle ? cs.primary : cs.outline,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Karışık sıra',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            color: shuffle ? cs.primary : cs.onSurface,
                          ),
                        ),
                      ),
                      Switch(
                        value: shuffle,
                        onChanged: onShuffleChanged,
                        materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ── Başlat butonu ───────────────────────────────
              FilledButton.icon(
                onPressed: photoCount > 0 ? onStart : null,
                icon: const Icon(Icons.play_arrow_rounded, size: 22),
                label: Text(
                  !isAnySelected
                      ? 'Ders seç'
                      : photoCount > 0
                          ? 'Tekrarı Başlat  ·  $photoCount soru'
                          : 'Seçili derslerde fotoğraf yok',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
