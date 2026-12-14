class UserModel {
  final String id;
  final String username;
  final String password;
  final String fullName;
  final String role; // 'YÖNETİCİ', 'ÜRETİM', 'SATIŞ', 'DEPO', 'MUHASEBE'
  final List<String> allowedModules;
  final DateTime createdAt;

  const UserModel({
    required this.id,
    required this.username,
    required this.password,
    required this.fullName,
    required this.role,
    required this.allowedModules,
    required this.createdAt,
  });

  String get name => fullName.isNotEmpty ? fullName : username;

  bool hasAccess(String moduleKey) {
    if (role == 'YÖNETİCİ' || allowedModules.contains('all')) return true;
    if (moduleKey == 'maturity_calculator') {
      return allowedModules.contains('finance') || allowedModules.contains('sales') || allowedModules.contains('maturity_calculator');
    }
    return allowedModules.contains(moduleKey);
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'username': username,
    'password': password,
    'full_name': fullName,
    'role': role,
    'allowed_modules': allowedModules,
    'created_at': createdAt.toIso8601String(),
  };

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: (map['id'] ?? map['userId']) as String? ?? '',
      username: map['username'] as String? ?? '',
      password: map['password'] as String? ?? '',
      fullName: (map['full_name'] ?? map['fullName']) as String? ?? '',
      role: map['role'] as String? ?? 'OPERATÖR',
      allowedModules: List<String>.from(map['allowed_modules'] ?? map['allowedModules'] ?? ['dashboard']),
      createdAt: map['created_at'] != null 
          ? (DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now())
          : (map['createdAt'] != null 
              ? (DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()) 
              : DateTime.now()),
    );
  }

  UserModel copyWith({
    String? id,
    String? username,
    String? password,
    String? fullName,
    String? role,
    List<String>? allowedModules,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      username: username ?? this.username,
      password: password ?? this.password,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      allowedModules: allowedModules ?? this.allowedModules,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
