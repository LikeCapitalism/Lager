enum BusinessType {
  retail('RETAIL', '🛒', 'Retail store'),
  restaurant('RESTAURANT', '🍽', 'Restaurant / kitchen'),
  warehouse('WAREHOUSE', '🏭', 'Warehouse / distribution'),
  workshop('WORKSHOP', '🛠', 'Workshop / repair'),
  ecommerce('ECOMMERCE', '📦', 'E-commerce'),
  exploring('EXPLORING', '✨', 'Just exploring');

  const BusinessType(this.wire, this.emoji, this.label);

  final String wire;
  final String emoji;
  final String label;

  static BusinessType parse(String value) =>
      values.firstWhere((type) => type.wire == value);
}

enum Role {
  owner('OWNER', 'Owner / founder'),
  manager('MANAGER', 'Manager'),
  staff('STAFF', 'Staff / warehouse worker'),
  developer('DEVELOPER', 'Developer');

  const Role(this.wire, this.label);

  final String wire;
  final String label;

  static Role parse(String value) =>
      values.firstWhere((role) => role.wire == value);
}

enum MovementType {
  restock('RESTOCK', 'Restock'),
  sale('SALE', 'Sale'),
  damage('DAMAGE', 'Damage'),
  transfer('TRANSFER', 'Transfer'),
  count('COUNT', 'Count');

  const MovementType(this.wire, this.label);

  final String wire;
  final String label;

  static MovementType parse(String value) =>
      values.firstWhere((type) => type.wire == value);

  int apply(int current, int amount) => switch (this) {
    restock => current + amount,
    count => amount,
    _ => current - amount,
  };
}

enum StockFilter { all, low, out }

class User {
  const User({required this.id, required this.email, required this.name});

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id'] as String,
    email: json['email'] as String,
    name: json['name'] as String,
  );

  final String id;
  final String email;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'email': email, 'name': name};
}

class Workspace {
  const Workspace({
    required this.id,
    required this.name,
    required this.businessType,
    required this.currency,
    required this.accent,
    required this.role,
  });

  factory Workspace.fromJson(Map<String, dynamic> json) => Workspace(
    id: json['id'] as String,
    name: json['name'] as String,
    businessType: BusinessType.parse(json['businessType'] as String),
    currency: json['currency'] as String,
    accent: json['accent'] as String,
    role: Role.parse(json['role'] as String),
  );

  final String id;
  final String name;
  final BusinessType businessType;
  final String currency;
  final String accent;
  final Role role;

  bool get canManage => role != Role.staff;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'businessType': businessType.wire,
    'currency': currency,
    'accent': accent,
    'role': role.wire,
  };
}

class Session {
  const Session({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
    required this.workspaces,
    required this.activeWorkspaceId,
  });

  factory Session.fromJson(Map<String, dynamic> json) {
    final workspaces = [
      for (final w in json['workspaces'] as List<dynamic>)
        Workspace.fromJson(w as Map<String, dynamic>),
    ];
    return Session(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      user: User.fromJson(json['user'] as Map<String, dynamic>),
      workspaces: workspaces,
      activeWorkspaceId:
          json['activeWorkspaceId'] as String? ??
          (workspaces.isEmpty ? null : workspaces.first.id),
    );
  }

  final String accessToken;
  final String refreshToken;
  final User user;
  final List<Workspace> workspaces;
  final String? activeWorkspaceId;

  Workspace? get workspace {
    for (final w in workspaces) {
      if (w.id == activeWorkspaceId) return w;
    }
    return workspaces.isEmpty ? null : workspaces.first;
  }

  Session copyWith({
    String? accessToken,
    String? refreshToken,
    User? user,
    List<Workspace>? workspaces,
    String? activeWorkspaceId,
  }) => Session(
    accessToken: accessToken ?? this.accessToken,
    refreshToken: refreshToken ?? this.refreshToken,
    user: user ?? this.user,
    workspaces: workspaces ?? this.workspaces,
    activeWorkspaceId: activeWorkspaceId ?? this.activeWorkspaceId,
  );

  Map<String, dynamic> toJson() => {
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'user': user.toJson(),
    'workspaces': [for (final w in workspaces) w.toJson()],
    'activeWorkspaceId': activeWorkspaceId,
  };
}

class Variant {
  const Variant({
    required this.id,
    required this.name,
    required this.sku,
    required this.quantity,
  });

  factory Variant.fromJson(Map<String, dynamic> json) => Variant(
    id: json['id'] as String,
    name: json['name'] as String,
    sku: json['sku'] as String,
    quantity: json['quantity'] as int,
  );

  final String id;
  final String name;
  final String sku;
  final int quantity;
}

class StockPoint {
  const StockPoint(this.at, this.quantity);

  final DateTime at;
  final int quantity;
}

class Item {
  const Item({
    required this.id,
    required this.name,
    required this.sku,
    required this.barcode,
    required this.category,
    required this.imageUrl,
    required this.quantity,
    required this.reorderPoint,
    required this.unitCostCents,
    required this.supplier,
    required this.location,
    required this.status,
    required this.variants,
    this.history = const [],
  });

  factory Item.fromJson(Map<String, dynamic> json) => Item(
    id: json['id'] as String,
    name: json['name'] as String,
    sku: json['sku'] as String,
    barcode: json['barcode'] as String?,
    category: json['category'] as String?,
    imageUrl: json['imageUrl'] as String?,
    quantity: json['quantity'] as int,
    reorderPoint: json['reorderPoint'] as int,
    unitCostCents: json['unitCostCents'] as int,
    supplier: json['supplier'] as String?,
    location: json['location'] as String?,
    status: json['status'] as String,
    variants: [
      for (final v in json['variants'] as List<dynamic>)
        Variant.fromJson(v as Map<String, dynamic>),
    ],
    history: [
      for (final p in (json['history'] as List<dynamic>? ?? const []))
        StockPoint(
          DateTime.parse((p as Map<String, dynamic>)['at'] as String),
          p['quantity'] as int,
        ),
    ],
  );

  final String id;
  final String name;
  final String sku;
  final String? barcode;
  final String? category;
  final String? imageUrl;
  final int quantity;
  final int reorderPoint;
  final int unitCostCents;
  final String? supplier;
  final String? location;
  final String status;
  final List<Variant> variants;
  final List<StockPoint> history;
}

class Movement {
  const Movement({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.type,
    required this.delta,
    required this.resultingQty,
    required this.reason,
    required this.toLocation,
    required this.userName,
    required this.createdAt,
  });

  factory Movement.fromJson(Map<String, dynamic> json) => Movement(
    id: json['id'] as String,
    itemId: json['itemId'] as String,
    itemName: json['itemName'] as String,
    type: MovementType.parse(json['type'] as String),
    delta: json['delta'] as int,
    resultingQty: json['resultingQty'] as int,
    reason: json['reason'] as String?,
    toLocation: json['toLocation'] as String?,
    userName: json['userName'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
  );

  final String id;
  final String itemId;
  final String itemName;
  final MovementType type;
  final int delta;
  final int resultingQty;
  final String? reason;
  final String? toLocation;
  final String? userName;
  final DateTime createdAt;
}

class DashboardStats {
  const DashboardStats({
    required this.totalSkus,
    required this.lowStock,
    required this.outOfStock,
    required this.todayMovements,
    required this.warehouseValueCents,
    required this.currency,
  });

  factory DashboardStats.fromJson(Map<String, dynamic> json) => DashboardStats(
    totalSkus: json['totalSkus'] as int,
    lowStock: json['lowStock'] as int,
    outOfStock: json['outOfStock'] as int,
    todayMovements: json['todayMovements'] as int,
    warehouseValueCents: json['warehouseValueCents'] as int,
    currency: json['currency'] as String,
  );

  final int totalSkus;
  final int lowStock;
  final int outOfStock;
  final int todayMovements;
  final int warehouseValueCents;
  final String currency;
}

class StockAlert {
  const StockAlert({
    required this.itemId,
    required this.name,
    required this.sku,
    required this.quantity,
    required this.reorderPoint,
  });

  factory StockAlert.fromJson(Map<String, dynamic> json) => StockAlert(
    itemId: json['itemId'] as String,
    name: json['name'] as String,
    sku: json['sku'] as String,
    quantity: json['quantity'] as int,
    reorderPoint: json['reorderPoint'] as int,
  );

  final String itemId;
  final String name;
  final String sku;
  final int quantity;
  final int reorderPoint;
}

class OnboardingDraft {
  const OnboardingDraft({
    this.businessType,
    this.role,
    this.workspaceName = '',
    this.currency,
  });

  factory OnboardingDraft.fromJson(Map<String, dynamic> json) =>
      OnboardingDraft(
        businessType: json['businessType'] == null
            ? null
            : BusinessType.parse(json['businessType'] as String),
        role: json['role'] == null ? null : Role.parse(json['role'] as String),
        workspaceName: json['workspaceName'] as String? ?? '',
        currency: json['currency'] as String?,
      );

  final BusinessType? businessType;
  final Role? role;
  final String workspaceName;
  final String? currency;

  bool get complete =>
      businessType != null &&
      role != null &&
      workspaceName.trim().isNotEmpty &&
      currency != null;

  Map<String, dynamic> toJson() => {
    'businessType': businessType?.wire,
    'role': role?.wire,
    'workspaceName': workspaceName,
    'currency': currency,
  };
}
