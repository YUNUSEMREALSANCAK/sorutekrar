import 'dart:io';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/image_storage.dart';
import 'review_screen.dart';

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  List<PhotoEntry> _photos = [];
  Map<int, String> _catNames = {};
  bool _loading = true;

  // ── Çoklu seçim modu ─────────────────────────────────────────────────
  bool _selectMode = false;
  final Set<int> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_loading) setState(() => _loading = true);
    final photos = await DatabaseService.instance.savedPhotos();
    final cats = await DatabaseService.instance.getCategories();
    if (!mounted) return;
    setState(() {
      _photos = photos;
      _catNames = {for (final c in cats) c.id: c.name};
      _loading = false;
    });
  }

  // ── Seçim modu yönetimi ──────────────────────────────────────────────

  void _enterSelectMode(int firstId) {
    setState(() {
      _selectMode = true;
      _selectedIds
        ..clear()
        ..add(firstId);
    });
  }

  void _exitSelectMode() {
    setState(() {
      _selectMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleItem(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _selectMode = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _selectAll() {
    setState(() => _selectedIds.addAll(_photos.map((p) => p.id)));
  }

  // ── Toplu kaldırma ───────────────────────────────────────────────────
  Future<void> _unsaveSelected() async {
    final count = _selectedIds.length;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Seçilenleri kaldır'),
        content: Text(
          count == 1
              ? '1 soru kaydedilenler listesinden çıkarılacak.\nAsıl derse ait fotoğraf silinmez.'
              : '$count soru kaydedilenler listesinden çıkarılacak.\nAsıl derslerdeki fotoğraflar silinmez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text('$count Soruyu Kaldır'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    await DatabaseService.instance.unsavePhotos(_selectedIds.toList());
    _exitSelectMode();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$count soru kaydedilenlerden kaldırıldı'),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final allSelected =
        _photos.isNotEmpty && _selectedIds.length == _photos.length;

    return PopScope(
      canPop: !_selectMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitSelectMode();
      },
      child: Scaffold(
        appBar: _selectMode
            ? AppBar(
                backgroundColor: const Color(0xFFFF8F00).withValues(alpha: 0.15),
                foregroundColor: cs.onSurface,
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: _exitSelectMode,
                ),
                title: Text('${_selectedIds.length} seçildi'),
                actions: [
                  TextButton(
                    onPressed: allSelected ? null : _selectAll,
                    child: const Text('Tümünü Seç'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.bookmark_remove_outlined),
                    tooltip: 'Seçilenleri kaldır',
                    onPressed:
                        _selectedIds.isEmpty ? null : _unsaveSelected,
                  ),
                  const SizedBox(width: 4),
                ],
              )
            : AppBar(
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bookmark_rounded,
                        size: 20, color: Color(0xFFFFB300)),
                    const SizedBox(width: 8),
                    const Text('Kayıtlı Sorular'),
                  ],
                ),
              ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _photos.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF8F00).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.bookmark_border_rounded,
                            size: 40, color: Color(0xFFFF8F00)),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Henüz kayıtlı soru yok',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tekrar yaparken sağ üstteki\nbookmark ikonu ile soruları kaydet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: cs.outline, height: 1.5),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                children: [
                  // ── Başlık ──────────────────────────────────────
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    color: cs.surfaceContainerLow,
                    child: Row(
                      children: [
                        const Icon(Icons.bookmark_rounded,
                            size: 16, color: Color(0xFFFF8F00)),
                        const SizedBox(width: 8),
                        Text(
                          '${_photos.length} kayıtlı soru',
                          style: TextStyle(
                              fontSize: 13,
                              color: cs.outline,
                              fontWeight: FontWeight.w500),
                        ),
                        const Spacer(),
                        Text(
                          _selectMode
                              ? '${_selectedIds.length} / ${_photos.length} seçildi'
                              : 'Uzun bas → seç',
                          style: TextStyle(
                              fontSize: 12,
                              color: cs.outline.withValues(alpha: 0.7)),
                        ),
                      ],
                    ),
                  ),
                  // ── Izgara ──────────────────────────────────────
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: _photos.length,
                      itemBuilder: (context, i) {
                        final p = _photos[i];
                        final path = ImageStorage.instance
                            .pathForFileName(p.fileName);
                        final isSelected = _selectedIds.contains(p.id);
                        return _SavedGridItem(
                          path: path,
                          isSelectMode: _selectMode,
                          isSelected: isSelected,
                          onTap: _selectMode
                              ? () => _toggleItem(p.id)
                              : () => Navigator.of(context)
                                    .push(MaterialPageRoute<void>(
                                      builder: (_) => ReviewScreen(
                                        title: 'Kayıtlı Sorular',
                                        photos: _photos,
                                        categoryNameForPhoto: (ph) =>
                                            _catNames[ph.categoryId] ?? '—',
                                        initialIndex: i,
                                      ),
                                    ))
                                    .then((_) => _load()),
                          onLongPress: _selectMode
                              ? () => _toggleItem(p.id)
                              : () => _enterSelectMode(p.id),
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _SavedGridItem extends StatelessWidget {
  const _SavedGridItem({
    required this.path,
    required this.isSelectMode,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
  });

  final String path;
  final bool isSelectMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Material(
        color: Colors.grey.shade200,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.file(
                File(path),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Center(
                  child: Icon(Icons.broken_image_outlined,
                      color: Colors.grey.shade400, size: 32),
                ),
              ),
              // Seçim modu karartma
              if (isSelectMode)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  color: isSelected
                      ? cs.primary.withValues(alpha: 0.35)
                      : Colors.black.withValues(alpha: 0.12),
                ),
              // Checkbox (seçim modunda)
              if (isSelectMode)
                Positioned(
                  top: 6,
                  left: 6,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: isSelected ? cs.primary : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            isSelected ? cs.primary : Colors.white60,
                        width: 2,
                      ),
                      boxShadow: const [
                        BoxShadow(blurRadius: 4, color: Colors.black26),
                      ],
                    ),
                    child: isSelected
                        ? const Icon(Icons.check,
                            size: 14, color: Colors.white)
                        : null,
                  ),
                ),
              // Bookmark rozeti (normal modda)
              if (!isSelectMode)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(Icons.bookmark_rounded,
                        size: 14, color: Color(0xFFFFB300)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
