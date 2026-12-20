// lib/data/models/user_model.dart
// Model data pengguna dengan JSON serialization

class UserModel {
  final String id;
  final String username;
  final String email;
  final String role;
  final String status;
  final String? namaLengkap;
  final String? phone;
  final String? guruId;
  final String? waliId;
  final String? fotoProfil;
  final String? nomorHpWali;
  final String? identitasId;
  final String? tanggalLahir;
  final bool isApproved;

  const UserModel({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    required this.status,
    this.namaLengkap,
    this.phone,
    this.guruId,
    this.waliId,
    this.fotoProfil,
    this.nomorHpWali,
    this.identitasId,
    this.tanggalLahir,
    this.isApproved = false,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: (json['role'] ?? json['role_nama'])?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      namaLengkap: json['nama_lengkap']?.toString(),
      phone: (json['phone'] ?? json['no_telepon'])?.toString(),
      guruId: json['guru_id']?.toString(),
      waliId: json['wali_id']?.toString(),
      fotoProfil: (json['foto_profil'] ?? json['foto_url'] ?? json['avatar_url'])?.toString(),
      nomorHpWali: json['nomor_hp_wali']?.toString(),
      identitasId: json['identitas_id']?.toString(),
      tanggalLahir: json['tanggal_lahir']?.toString(),
      isApproved: json['is_approved'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'email': email,
        'role': role,
        'status': status,
        'nama_lengkap': namaLengkap,
        'phone': phone,
        'guru_id': guruId,
        'wali_id': waliId,
        'foto_profil': fotoProfil,
        'nomor_hp_wali': nomorHpWali,
        'identitas_id': identitasId,
        'tanggal_lahir': tanggalLahir,
        'is_approved': isApproved,
      };

  String? get fotoUrl => fotoProfil;

  String get displayName => namaLengkap?.isNotEmpty == true ? namaLengkap! : username;
  String get initials => displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';
  bool get isAdmin => role == 'admin';
  bool get isGuru => role == 'guru';
  bool get isWali => role == 'wali';
  bool get isActive => status.toLowerCase() == 'active' || isApproved || role.toLowerCase() == 'admin';
  bool get isPending => !isActive && (status.toLowerCase() == 'pending' || !isApproved);

  UserModel copyWith({
    String? id,
    String? username,
    String? email,
    String? role,
    String? status,
    String? namaLengkap,
    String? phone,
    String? guruId,
    String? waliId,
  }) {
    return UserModel(
      id: id ?? this.id,
      username: username ?? this.username,
      email: email ?? this.email,
      role: role ?? this.role,
      status: status ?? this.status,
      namaLengkap: namaLengkap ?? this.namaLengkap,
      phone: phone ?? this.phone,
      guruId: guruId ?? this.guruId,
      waliId: waliId ?? this.waliId,
    );
  }
}

// ── Auth Response
class AuthResponse {
  final String accessToken;
  final String tokenType;
  final String? refreshToken;
  final UserModel user;

  const AuthResponse({
    required this.accessToken,
    required this.tokenType,
    this.refreshToken,
    required this.user,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      accessToken: json['access_token']?.toString() ?? '',
      tokenType: json['token_type']?.toString() ?? 'bearer',
      refreshToken: json['refresh_token']?.toString(),
      user: UserModel.fromJson(json['user'] ?? {}),
    );
  }
}

// ── Login Request
class LoginRequest {
  final String identifier;
  final String password;
  final String? role;

  const LoginRequest({
    required this.identifier,
    required this.password,
    this.role,
  });

  Map<String, dynamic> toJson() => {
        'identifier': identifier,
        'username': identifier,
        'password': password,
        if (role != null) 'role': role,
      };
}

// ── Register Request
class RegisterRequest {
  final String username;
  final String email;
  final String password;
  final String role; // 'guru' | 'wali'
  final String? namaLengkap;
  final String? phone;

  const RegisterRequest({
    required this.username,
    required this.email,
    required this.password,
    required this.role,
    this.namaLengkap,
    this.phone,
  });

  Map<String, dynamic> toJson() => {
        'username': username,
        'email': email,
        'password': password,
        'role': role,
        if (namaLengkap != null) 'nama_lengkap': namaLengkap,
        if (phone != null) 'phone': phone,
      };
}
