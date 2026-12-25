/// In-memory backup that passed [BackupValidator]. Restore writes this as-is.
class BackupSnapshot {
  const BackupSnapshot({
    required this.themeMode,
    required this.stores,
    required this.lists,
    required this.items,
    required this.inboxItems,
    required this.wishlistItems,
  });

  /// `system`, `light` or `dark`. Missing settings become `system`.
  final String themeMode;
  final List<BackupStore> stores;
  final List<BackupList> lists;
  final List<BackupItem> items;
  final List<BackupInboxItem> inboxItems;
  final List<BackupWishlistItem> wishlistItems;
}

/// One store row from a validated backup.
class BackupStore {
  const BackupStore({
    required this.id,
    required this.name,
    required this.colorKey,
    required this.address,
    required this.note,
    required this.archivedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String colorKey;
  final String? address;
  final String? note;
  final DateTime? archivedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// One shopping-list row from a validated backup.
class BackupList {
  const BackupList({
    required this.id,
    required this.storeId,
    required this.name,
    required this.archivedAt,
    required this.archiveReason,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String storeId;
  final String name;
  final DateTime? archivedAt;
  final String? archiveReason;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// One list-item row from a validated backup.
class BackupItem {
  const BackupItem({
    required this.id,
    required this.listId,
    required this.title,
    required this.description,
    required this.isPurchased,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String listId;
  final String title;
  final String? description;
  final bool isPurchased;
  final int position;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// One inbox row from a validated backup.
class BackupInboxItem {
  const BackupInboxItem({
    required this.id,
    required this.title,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// One wishlist row from a validated backup.
class BackupWishlistItem {
  const BackupWishlistItem({
    required this.id,
    required this.storeId,
    required this.title,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String storeId;
  final String title;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;
}
