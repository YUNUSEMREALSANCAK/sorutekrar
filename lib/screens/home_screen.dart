import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/image_storage.dart';
import 'category_screen.dart';
import 'review_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Category> _categories = [];
  Map<int, int> _counts = {};
  int _total = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final cats = await DatabaseService.instance.getCategories();
    final counts = <int, int>{};
    var total = 0;
    for (final c in cats) {
      final n = await DatabaseService.instance.countPhotosInCategory(c.id);
      counts[c.id] = n;
      total += n;
    }
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _counts = counts;
      _total = total;
      _loading = false;
    });
  }

  Future<void> _addCategory() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Yeni kategori'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Örn: Matematik — Türev',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (v) => Navigator.pop(c, v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('İptal')),
          FilledButton(
            onPressed: () => Navigator.pop(c, controller.text.trim()),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    try {
      await DatabaseService.instance.insertCategory(name);
      await _refresh();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bu isimde bir kategori zaten var.')),
      );
    }
  }

  Future<void> _pickCategoryAndImport() async {
    if (_categories.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Önce bir kategori oluştur (sağ üst +).'),
        ),
      );
      return;
    }

    Category? selected = _categories.first;
    final picked = await showModalBottomSheet<Category>(
      context: context,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (context, setModal) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Fotoğraflar hangi kategoriye eklensin?',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Category>(
                    value: selected,
                    items: _categories
                        .map(
                          (cat) => DropdownMenuItem(
                            value: cat,
                            child: Text(cat.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setModal(() => selected = v),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(c, selected),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galeriden seç'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (picked == null || !mounted) return;

    final picker = ImagePicker();
    final files = await picker.pickMultiImage(imageQuality: 92);
    if (files.isEmpty || !mounted) return;

    var ok = 0;
    for (final x in files) {
      try {
        final fileName = await ImageStorage.instance.copyFromXFile(x.path);
        await DatabaseService.instance.insertPhoto(
          categoryId: picked.id,
          fileName: fileName,
        );
        ok++;
      } catch (_) {}
    }
    await _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$ok fotoğraf "${picked.name}" kategorisine eklendi')),
    );
  }

  Future<void> _mixedReview() async {
    final all = await DatabaseService.instance.allPhotos();
    if (all.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce galeriden fotoğraf ekle.')),
      );
      return;
    }
    final cats = await DatabaseService.instance.getCategories();
    final names = {for (final c in cats) c.id: c.name};
    final shuffled = List<PhotoEntry>.from(all)..shuffle(Random());

    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ReviewScreen(
          title: 'Karışık tekrar',
          photos: shuffled,
          categoryNameForPhoto: (p) => names[p.categoryId] ?? '—',
        ),
      ),
    );
  }

  Future<void> _categoryReview(Category cat) async {
    final photos = await DatabaseService.instance.photosForCategory(cat.id);
    if (photos.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bu kategoride fotoğraf yok.')),
      );
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ReviewScreen(
          title: cat.name,
          photos: photos,
          categoryNameForPhoto: (_) => cat.name,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Soru Tekrarı'),
        actions: [
          IconButton(
            onPressed: _addCategory,
            icon: const Icon(Icons.create_new_folder_outlined),
            tooltip: 'Kategori ekle',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: _total == 0 ? null : _mixedReview,
                            icon: const Icon(Icons.shuffle),
                            label: const Text('Karışık tekrar (tüm kategoriler)'),
                          ),
                          if (_total == 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                'Galeriden fotoğraf ekleyince buradan karışık çalışabilirsin.',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.outline,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (_categories.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.folder_open,
                                size: 72,
                                color: Theme.of(context).colorScheme.outline,
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'İlk olarak bir kategori oluştur,\nsonra galeriden yanlış soru fotoğraflarını ekle.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, i) {
                            final cat = _categories[i];
                            final n = _counts[cat.id] ?? 0;
                            return Card(
                              margin: const EdgeInsets.symmetric(
                                vertical: 4,
                                horizontal: 8,
                              ),
                              child: ListTile(
                                title: Text(cat.name),
                                subtitle: Text('$n fotoğraf'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Bu kategoride tekrar',
                                      icon: const Icon(Icons.view_carousel_outlined),
                                      onPressed: n == 0 ? null : () => _categoryReview(cat),
                                    ),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                                onTap: () async {
                                  await Navigator.of(context).push<bool>(
                                    MaterialPageRoute(
                                      builder: (_) => CategoryScreen(category: cat),
                                    ),
                                  );
                                  await _refresh();
                                },
                              ),
                            );
                          },
                          childCount: _categories.length,
                        ),
                      ),
                    ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _pickCategoryAndImport,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('Fotoğraf ekle'),
      ),
    );
  }
}
