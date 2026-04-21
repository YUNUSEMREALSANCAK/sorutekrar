import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/image_storage.dart';
import 'review_screen.dart';

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key, required this.category});

  final Category category;

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  List<PhotoEntry> _photos = [];
  bool _loading = true;

  // ── Çoklu seçim modu ───────────────────────────────────────────────
  bool _selectMode = false;
  final Set<int> _selectedIds = {};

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

  Future<void> _deleteSelected() async {
    final count = _selectedIds.length;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Seçilenleri sil'),
        content: Text(
          count == 1
              ? '1 fotoğraf kalıcı olarak silinecek.'
              : '$count fotoğraf kalıcı olarak silinecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text('$count Fotoğrafı Sil'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    await DatabaseService.instance.deletePhotos(_selectedIds.toList());
    _exitSelectMode();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$count fotoğraf silindi'),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_loading) setState(() => _loading = true);
    final list = await DatabaseService.instance
        .photosForCategory(widget.category.id);
    if (mounted) {
      setState(() {
        _photos = list;
        _loading = false;
      });
    }
  }

  Future<void> _addFromGallery() async {
    final picker = ImagePicker();
    final files = await picker.pickMultiImage();
    if (files.isEmpty || !mounted) return;

    // ── 1. İnceleme aşaması – ilerleme dialogu ───────────────────────────
    final inspectProgress = ValueNotifier<_ProgressState>(
      _ProgressState(
        label: 'Fotoğraflar inceleniyor…',
        done: 0,
        total: files.length,
      ),
    );
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ProgressDialog(progress: inspectProgress),
    ));
    // Dialog render edilmeden önce döngü başlamasın; bir frame bekle
    await Future<void>.delayed(Duration.zero);

    // ── 2. Hash hesapla; her fotoğrafı 3 gruba ayır ───────────────────
    //   newPhotos      → hiçbir yerde yok
    //   sameCategDups  → bu kategoride zaten var
    //   otherCateg     → başka kategorilerde var, buraya henüz eklenmemiş
    final newPhotos = <_PhotoItem>[];
    final sameCategDups = <_PhotoItem>[];
    final otherCategItems = <_PhotoItem>[];

    try {
      for (int i = 0; i < files.length; i++) {
        inspectProgress.value = _ProgressState(
          label: 'Fotoğraflar inceleniyor…',
          done: i,
          total: files.length,
        );
        try {
          final x = files[i];
          final hash = await ImageStorage.instance.computeHash(x.path);
          final inThis = await DatabaseService.instance.photoExistsByHash(
            widget.category.id,
            hash,
          );
          if (inThis) {
            sameCategDups.add(_PhotoItem(file: x, hash: hash, otherCats: []));
          } else {
            final others = await DatabaseService.instance
                .otherCategoriesContainingHash(widget.category.id, hash);
            if (others.isNotEmpty) {
              otherCategItems
                  .add(_PhotoItem(file: x, hash: hash, otherCats: others));
            } else {
              newPhotos.add(_PhotoItem(file: x, hash: hash, otherCats: []));
            }
          }
        } catch (_) {}
        inspectProgress.value = _ProgressState(
          label: 'Fotoğraflar inceleniyor…',
          done: i + 1,
          total: files.length,
        );
      }
    } finally {
      inspectProgress.dispose();
      if (mounted) Navigator.of(context).pop();
    }

    if (!mounted) return;

    // ── 3. Bildirim gerekiyor mu? ────────────────────────────────────────
    final needsDialog = sameCategDups.isNotEmpty || otherCategItems.isNotEmpty;
    List<_PhotoItem> toAdd;

    if (!needsDialog) {
      toAdd = newPhotos;
    } else {
      final otherCatNames = <String>{};
      for (final it in otherCategItems) {
        otherCatNames.addAll(it.otherCats);
      }
      final action = await showDialog<_DupAction>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DuplicateDialog(
          categoryName: widget.category.name,
          newCount: newPhotos.length,
          sameCategDupCount: sameCategDups.length,
          otherCategCount: otherCategItems.length,
          otherCategoryNames: otherCatNames.toList()..sort(),
        ),
      );
      if (action == null || !mounted) return;
      switch (action) {
        case _DupAction.skipSameDups:
          toAdd = [...newPhotos, ...otherCategItems];
        case _DupAction.addAll:
          toAdd = [...newPhotos, ...sameCategDups, ...otherCategItems];
      }
    }

    // ── 4. Ekleme aşaması – ilerleme dialogu ─────────────────────────────
    if (toAdd.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Eklenecek fotoğraf yok'),
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
      return;
    }

    final addProgress = ValueNotifier<_ProgressState>(
      _ProgressState(
        label: 'Fotoğraflar ekleniyor…',
        done: 0,
        total: toAdd.length,
      ),
    );
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ProgressDialog(progress: addProgress),
    ));
    await Future<void>.delayed(Duration.zero);

    var added = 0;
    try {
      for (int i = 0; i < toAdd.length; i++) {
        addProgress.value = _ProgressState(
          label: 'Fotoğraflar ekleniyor…',
          done: i,
          total: toAdd.length,
        );
        try {
          final item = toAdd[i];
          final name =
              await ImageStorage.instance.copyFromXFile(item.file.path);
          await DatabaseService.instance.insertPhoto(
            categoryId: widget.category.id,
            fileName: name,
            fileHash: item.hash,
          );
          added++;
        } catch (_) {}
        addProgress.value = _ProgressState(
          label: 'Fotoğraflar ekleniyor…',
          done: i + 1,
          total: toAdd.length,
        );
      }
    } finally {
      addProgress.dispose();
      if (mounted) Navigator.of(context).pop();
    }

    await _load();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            added == 1 ? '1 fotoğraf eklendi' : '$added fotoğraf eklendi'),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _deleteCategory() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Dersi sil'),
        content: Text(
          '"${widget.category.name}" dersi ve içindeki tüm fotoğraflar silinecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    await DatabaseService.instance.deleteCategory(widget.category.id);
    if (mounted) Navigator.of(context).pop(true);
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
                backgroundColor: cs.primaryContainer,
                foregroundColor: cs.onPrimaryContainer,
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: _exitSelectMode,
                ),
                title: Text('${_selectedIds.length} seçildi'),
                actions: [
                  TextButton(
                    onPressed: allSelected ? null : _selectAll,
                    child: Text(
                      'Tümünü Seç',
                      style: TextStyle(color: cs.onPrimaryContainer),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_rounded, color: cs.error),
                    tooltip: 'Seçilenleri sil',
                    onPressed: _selectedIds.isEmpty ? null : _deleteSelected,
                  ),
                  const SizedBox(width: 4),
                ],
              )
            : AppBar(
                title: Text(widget.category.name),
                actions: [
                  IconButton(
                    icon: Icon(Icons.delete_outline, color: cs.error),
                    onPressed: _deleteCategory,
                    tooltip: 'Dersi sil',
                  ),
                  const SizedBox(width: 4),
                ],
              ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _photos.isEmpty
            ? _EmptyCategory(onAdd: _addFromGallery)
            : Column(
                children: [
                  // ── Başlık ───────────────────────────────────────
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    color: cs.surfaceContainerLow,
                    child: Row(
                      children: [
                        Icon(Icons.photo_library_outlined,
                            size: 16, color: cs.outline),
                        const SizedBox(width: 8),
                        Text(
                          '${_photos.length} fotoğraf',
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
                  // ── Izgara ───────────────────────────────────────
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
                        return _GridItem(
                          path: path,
                          isSaved: p.isSaved,
                          isSelectMode: _selectMode,
                          isSelected: isSelected,
                          onTap: _selectMode
                              ? () => _toggleItem(p.id)
                              : () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => ReviewScreen(
                                        title: widget.category.name,
                                        photos: _photos,
                                        categoryNameForPhoto: (_) =>
                                            widget.category.name,
                                        initialIndex: i,
                                      ),
                                    ),
                                  ),
                          onLongPress: _selectMode
                              ? () => _toggleItem(p.id)
                              : () => _enterSelectMode(p.id),
                        );
                      },
                    ),
                  ),
                ],
              ),
        floatingActionButton: _selectMode
            ? null
            : FloatingActionButton.extended(
                onPressed: _addFromGallery,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('Fotoğraf Ekle'),
              ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _EmptyCategory extends StatelessWidget {
  const _EmptyCategory({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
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
              child: Icon(
                Icons.add_photo_alternate_outlined,
                size: 40,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Henüz fotoğraf yok',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Galerinden yanlış yaptığın\nsoru fotoğraflarını ekle.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.outline, height: 1.5),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galeriden Ekle'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridItem extends StatelessWidget {
  const _GridItem({
    required this.path,
    required this.isSaved,
    required this.isSelectMode,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
  });

  final String path;
  final bool isSaved;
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
              // Seçim modu karartma + checkbox
              if (isSelectMode)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  color: isSelected
                      ? cs.primary.withValues(alpha: 0.35)
                      : Colors.black.withValues(alpha: 0.12),
                ),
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
                        color: isSelected ? cs.primary : Colors.white60,
                        width: 2,
                      ),
                      boxShadow: const [
                        BoxShadow(blurRadius: 4, color: Colors.black26),
                      ],
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                ),
              // Bookmark rozeti (seçim modunda gizle)
              if (isSaved && !isSelectMode)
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

// ─────────────────────────────────────────────────────────────────────────────
// İlerleme dialogu
// ─────────────────────────────────────────────────────────────────────────────

class _ProgressState {
  const _ProgressState({
    required this.label,
    required this.done,
    required this.total,
  });

  final String label;
  final int done;
  final int total;

  double get fraction => total == 0 ? 0 : (done / total).clamp(0.0, 1.0);
  int get percent => (fraction * 100).round();
}

class _ProgressDialog extends StatelessWidget {
  const _ProgressDialog({required this.progress});

  final ValueNotifier<_ProgressState> progress;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: ValueListenableBuilder<_ProgressState>(
          valueListenable: progress,
          builder: (_, state, __) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Faz başlığı + dönen gösterge
              Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: cs.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      state.label,
                      style: tt.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // İlerleme çubuğu
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: state.fraction,
                  minHeight: 10,
                  backgroundColor: cs.surfaceContainerHighest,
                  color: cs.primary,
                ),
              ),
              const SizedBox(height: 10),

              // Sayaç + yüzde
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${state.done} / ${state.total} fotoğraf',
                    style: tt.bodySmall?.copyWith(color: cs.outline),
                  ),
                  Text(
                    '%${state.percent}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: cs.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Veri tipleri
// ─────────────────────────────────────────────────────────────────────────────

class _PhotoItem {
  const _PhotoItem({
    required this.file,
    required this.hash,
    required this.otherCats,
  });
  final XFile file;
  final String hash;
  final List<String> otherCats; // başka kategorilerin adları
}

enum _DupAction { skipSameDups, addAll }

// ─────────────────────────────────────────────────────────────────────────────
// Duplicate / çapraz-kategori diyalogu
// ─────────────────────────────────────────────────────────────────────────────

class _DuplicateDialog extends StatelessWidget {
  const _DuplicateDialog({
    required this.categoryName,
    required this.newCount,
    required this.sameCategDupCount,
    required this.otherCategCount,
    required this.otherCategoryNames,
  });

  final String categoryName;
  final int newCount;
  final int sameCategDupCount;
  final int otherCategCount;
  final List<String> otherCategoryNames;

  bool get _onlySameDups =>
      sameCategDupCount > 0 && otherCategCount == 0 && newCount == 0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    // "Tekrarları Atla" butonu: aynı kategoride tekrar var VE (yeni ya da başka dersteki var)
    final canSkip = sameCategDupCount > 0 && (newCount > 0 || otherCategCount > 0);

    return AlertDialog(
      icon: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: cs.errorContainer.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.compare_arrows_rounded, color: cs.error, size: 26),
      ),
      title: const Text('Fotoğraf kontrolü'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '"$categoryName" dersiyle karşılaştırıldı:',
              style: tt.bodySmall?.copyWith(color: cs.outline),
            ),
            const SizedBox(height: 16),

            // ── Yeni fotoğraflar ──────────────────────────────
            if (newCount > 0) ...[
              _InfoRow(
                icon: Icons.add_circle_outline_rounded,
                color: const Color(0xFF2E7D32),
                label: '$newCount fotoğraf yeni',
                sub: 'hiçbir derse eklenmemiş',
              ),
              const SizedBox(height: 10),
            ],

            // ── Aynı kategoride var ──────────────────────────
            if (sameCategDupCount > 0) ...[
              _InfoRow(
                icon: Icons.content_copy_rounded,
                color: cs.error,
                label: '$sameCategDupCount fotoğraf',
                sub: 'bu derse zaten ekli',
              ),
              const SizedBox(height: 10),
            ],

            // ── Başka kategorilerde var ──────────────────────
            if (otherCategCount > 0) ...[
              _InfoRow(
                icon: Icons.folder_copy_outlined,
                color: const Color(0xFFF57C00),
                label: '$otherCategCount fotoğraf başka derslerde var',
                sub: '',
              ),
              if (otherCategoryNames.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 30, top: 4),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: otherCategoryNames
                        .map(
                          (name) => Chip(
                            label: Text(
                              name,
                              style: TextStyle(
                                fontSize: 11,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: cs.surfaceContainerHighest,
                            padding: EdgeInsets.zero,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                        )
                        .toList(),
                  ),
                ),
              const SizedBox(height: 10),
            ],

            // ── Özet notu ────────────────────────────────────
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _buildNote(),
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        if (canSkip)
          OutlinedButton(
            onPressed: () => Navigator.pop(context, _DupAction.skipSameDups),
            child: const Text('Bu Derstekileri Atla'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _DupAction.addAll),
          child: Text(_onlySameDups ? 'Yine de Ekle' : 'Hepsini Ekle'),
        ),
      ],
    );
  }

  String _buildNote() {
    if (_onlySameDups) {
      return 'Seçtiğin fotoğrafların tamamı bu derse zaten ekli.';
    }
    if (canSkip) {
      final addable = newCount + otherCategCount;
      return '"Bu Derstekileri Atla" ile yalnızca $addable fotoğraf eklenir; '
          'bu derse zaten ekli olan $sameCategDupCount fotoğraf atlanır.';
    }
    return 'Seçtiğin fotoğraflardan bazıları başka derslerde de var. '
        'Aynı fotoğraf birden fazla derse eklenebilir.';
  }

  bool get canSkip =>
      sameCategDupCount > 0 && (newCount > 0 || otherCategCount > 0);
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.sub,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: Theme.of(context).textTheme.bodyMedium,
              children: [
                TextSpan(
                  text: label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (sub.isNotEmpty)
                  TextSpan(
                    text: '  $sub',
                    style: TextStyle(color: cs.outline, fontSize: 13),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
