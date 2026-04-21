class Category {
  const Category({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  final int id;
  final String name;
  final int createdAt;
}

class PhotoEntry {
  const PhotoEntry({
    required this.id,
    required this.categoryId,
    required this.fileName,
    required this.createdAt,
    this.isSaved = false,
  });

  final int id;
  final int categoryId;
  final String fileName;
  final int createdAt;
  final bool isSaved;

  PhotoEntry copyWith({bool? isSaved}) => PhotoEntry(
        id: id,
        categoryId: categoryId,
        fileName: fileName,
        createdAt: createdAt,
        isSaved: isSaved ?? this.isSaved,
      );
}
