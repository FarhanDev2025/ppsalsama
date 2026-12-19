// lib/data/models/presensi_model.dart
// Model data untuk Presensi Guru, Presensi Santri, Jadwal Mengajar, & Notifikasi

class JadwalModel {
  final String id;
  final String hari;
  final String jamMulai;
  final String jamSelesai;
  final String? mapelNama;
  final String? mapelKode;
  final String? kelasNama;
  final String? ruangan;
  final String? guruNama;
  final bool isAktif;

  const JadwalModel({
    required this.id,
    required this.hari,
    required this.jamMulai,
    required this.jamSelesai,
    this.mapelNama,
    this.mapelKode,
    this.kelasNama,
    this.ruangan,
    this.guruNama,
    this.isAktif = true,
  });

  factory JadwalModel.fromJson(Map<String, dynamic> json) {
    return JadwalModel(
      id: json['id']?.toString() ?? '',
      hari: json['hari']?.toString() ?? '',
      jamMulai: json['jam_mulai']?.toString() ?? '',
      jamSelesai: json['jam_selesai']?.toString() ?? '',
      mapelNama: json['mata_pelajaran'] is Map
          ? json['mata_pelajaran']['nama']?.toString()
          : (json['mata_pelajaran_nama'] ?? json['mapel_nama'])?.toString(),
      mapelKode: json['mata_pelajaran'] is Map
          ? json['mata_pelajaran']['kode']?.toString()
          : json['mapel_kode']?.toString(),
      kelasNama: json['kelas'] is Map
          ? json['kelas']['nama_kelas']?.toString()
          : json['kelas_nama']?.toString(),
      ruangan: json['ruangan']?.toString(),
      guruNama: json['guru'] is Map
          ? json['guru']['nama_lengkap']?.toString()
          : json['guru_nama']?.toString(),
      isAktif: json['is_active'] ?? json['is_aktif'] ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'hari': hari,
        'jam_mulai': jamMulai,
        'jam_selesai': jamSelesai,
        'mapel_nama': mapelNama,
        'mapel_kode': mapelKode,
        'kelas_nama': kelasNama,
        'ruangan': ruangan,
        'guru_nama': guruNama,
        'is_aktif': isAktif,
      };

  String get rentangWaktu => '$jamMulai - $jamSelesai';
}

class PresensiGuruModel {
  final String id;
  final String guruId;
  final String? namaGuru;
  final String tanggal;
  final String jamMasuk;
  final String? jamPulang;
  final String status; // 'hadir', 'terlambat', 'izin', 'sakit', 'alpa'
  final String statusApproval; // 'approved', 'pending', 'rejected'
  final double? latitude;
  final double? longitude;
  final double? jarakMeter;
  final bool isWithinRadius;
  final String? fotoUrl;
  final String? catatan;

  const PresensiGuruModel({
    required this.id,
    required this.guruId,
    this.namaGuru,
    required this.tanggal,
    required this.jamMasuk,
    this.jamPulang,
    required this.status,
    this.statusApproval = 'approved',
    this.latitude,
    this.longitude,
    this.jarakMeter,
    this.isWithinRadius = true,
    this.fotoUrl,
    this.catatan,
  });

  factory PresensiGuruModel.fromJson(Map<String, dynamic> json) {
    return PresensiGuruModel(
      id: json['id']?.toString() ?? '',
      guruId: json['guru_id']?.toString() ?? '',
      namaGuru: json['guru'] is Map
          ? json['guru']['nama_lengkap']?.toString()
          : json['nama_guru']?.toString(),
      tanggal: json['tanggal']?.toString() ?? '',
      jamMasuk: json['jam_masuk']?.toString() ?? '',
      jamPulang: json['jam_pulang']?.toString(),
      status: json['status']?.toString() ?? 'hadir',
      statusApproval: json['status_approval']?.toString() ?? 'approved',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      jarakMeter: (json['jarak_meter'] as num?)?.toDouble(),
      isWithinRadius: json['is_within_radius'] ?? true,
      fotoUrl: json['foto_url']?.toString(),
      catatan: json['catatan']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'guru_id': guruId,
        'nama_guru': namaGuru,
        'tanggal': tanggal,
        'jam_masuk': jamMasuk,
        'jam_pulang': jamPulang,
        'status': status,
        'status_approval': statusApproval,
        'latitude': latitude,
        'longitude': longitude,
        'jarak_meter': jarakMeter,
        'is_within_radius': isWithinRadius,
        'foto_url': fotoUrl,
        'catatan': catatan,
      };

  bool get isHadir => status.toLowerCase() == 'hadir';
  bool get isTerlambat => status.toLowerCase() == 'terlambat';
}

class PresensiSantriModel {
  final String id;
  final String santriId;
  final String namaSantri;
  final String? nisn;
  final String? kelas;
  final String tanggal;
  final String waktu;
  final String status; // 'hadir', 'terlambat', 'izin', 'sakit', 'alpa'
  final double? confidence;
  final String? fotoUrl;
  final String metode; // 'AI_FACE', 'MANUAL', 'QR'
  final String? catatan;

  const PresensiSantriModel({
    required this.id,
    required this.santriId,
    required this.namaSantri,
    this.nisn,
    this.kelas,
    required this.tanggal,
    required this.waktu,
    required this.status,
    this.confidence,
    this.fotoUrl,
    this.metode = 'AI_FACE',
    this.catatan,
  });

  factory PresensiSantriModel.fromJson(Map<String, dynamic> json) {
    String waktuVal = '';
    if (json['waktu_masuk'] != null) {
      waktuVal = json['waktu_masuk'].toString();
    } else if (json['waktu'] != null) {
      waktuVal = json['waktu'].toString();
    } else if (json['jam_masuk'] != null) {
      waktuVal = json['jam_masuk'].toString();
    }

    final double? conf = (json['similarity_score'] as num?)?.toDouble() ??
        (json['confidence_score'] as num?)?.toDouble() ??
        (json['confidence'] as num?)?.toDouble();

    return PresensiSantriModel(
      id: json['id']?.toString() ?? '',
      santriId: json['santri_id']?.toString() ?? '',
      namaSantri: json['santri_nama']?.toString() ??
          (json['santri'] is Map
              ? json['santri']['nama_lengkap']?.toString() ?? 'Santri'
              : json['nama_santri']?.toString() ?? 'Santri'),
      nisn: json['santri_nis']?.toString() ??
          (json['santri'] is Map
              ? json['santri']['nisn']?.toString() ?? json['santri']['nis']?.toString()
              : json['nisn']?.toString() ?? json['nis']?.toString()),
      kelas: json['kelas_nama']?.toString() ??
          (json['santri'] is Map && json['santri']['kelas'] is Map
              ? json['santri']['kelas']['nama_kelas']?.toString()
              : json['kelas']?.toString()),
      tanggal: json['tanggal']?.toString() ?? '',
      waktu: waktuVal,
      status: json['status']?.toString() ?? 'hadir',
      confidence: conf,
      fotoUrl: json['foto_url']?.toString() ?? json['foto']?.toString(),
      metode: json['lokasi_kamera']?.toString() ?? json['metode']?.toString() ?? 'Kamera AI',
      catatan: json['catatan']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'santri_id': santriId,
        'nama_santri': namaSantri,
        'nisn': nisn,
        'kelas': kelas,
        'tanggal': tanggal,
        'waktu': waktu,
        'status': status,
        'confidence': confidence,
        'foto_url': fotoUrl,
        'metode': metode,
        'catatan': catatan,
      };

  bool get isHadir => status.toLowerCase() == 'hadir';
  bool get isTerlambat => status.toLowerCase() == 'terlambat';
  bool get isIzin => status.toLowerCase() == 'izin' || status.toLowerCase() == 'sakit';
  bool get isAlpa => status.toLowerCase() == 'alpa' || status.toLowerCase() == 'tidak_hadir';
}

class SantriChildModel {
  final String id;
  final String namaLengkap;
  final String nisn;
  final String? kelasNama;
  final String? fotoUrl;
  final String statusKehadiranHariIni; // 'hadir', 'belum_hadir', 'izin', 'sakit'
  final String? jamHadirHariIni;

  const SantriChildModel({
    required this.id,
    required this.namaLengkap,
    required this.nisn,
    this.kelasNama,
    this.fotoUrl,
    this.statusKehadiranHariIni = 'belum_hadir',
    this.jamHadirHariIni,
  });

  factory SantriChildModel.fromJson(Map<String, dynamic> json) {
    return SantriChildModel(
      id: (json['santri_id'] ?? json['id'])?.toString() ?? '',
      namaLengkap: (json['nama_lengkap'] ?? json['nama'])?.toString() ?? '',
      nisn: (json['nisn'] ?? json['nis'])?.toString() ?? '',
      kelasNama: json['kelas'] is Map
          ? json['kelas']['nama_kelas']?.toString()
          : (json['kelas_nama'] ?? json['kelas'])?.toString(),
      fotoUrl: (json['foto_url'] ?? json['foto'])?.toString(),
      statusKehadiranHariIni: json['status_hari_ini']?.toString() ?? 'belum_hadir',
      jamHadirHariIni: json['jam_hadir']?.toString(),
    );
  }
}

class NotifikasiModel {
  final String id;
  final String judul;
  final String pesan;
  final String tipe; // 'presensi', 'sistem', 'pengumuman', 'peringatan'
  final bool isRead;
  final String createdAt;
  final Map<String, dynamic>? metadata;

  const NotifikasiModel({
    required this.id,
    required this.judul,
    required this.pesan,
    required this.tipe,
    this.isRead = false,
    required this.createdAt,
    this.metadata,
  });

  factory NotifikasiModel.fromJson(Map<String, dynamic> json) {
    return NotifikasiModel(
      id: json['id']?.toString() ?? '',
      judul: json['judul']?.toString() ?? '',
      pesan: json['pesan']?.toString() ?? '',
      tipe: json['tipe']?.toString() ?? 'sistem',
      isRead: json['is_read'] ?? json['dibaca'] ?? false,
      createdAt: json['created_at']?.toString() ?? '',
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'judul': judul,
        'pesan': pesan,
        'tipe': tipe,
        'is_read': isRead,
        'created_at': createdAt,
        'metadata': metadata,
      };
}

class CameraModel {
  final String id;
  final String nama;
  final String lokasi;
  final String tipe;
  final String streamUrl;
  final String status; // 'active', 'inactive', 'error'
  final double fps;
  final bool isActive;

  const CameraModel({
    required this.id,
    required this.nama,
    required this.lokasi,
    required this.tipe,
    required this.streamUrl,
    required this.status,
    this.fps = 25.0,
    this.isActive = true,
  });

  factory CameraModel.fromJson(Map<String, dynamic> json) {
    return CameraModel(
      id: json['id']?.toString() ?? '',
      nama: json['nama']?.toString() ?? 'Kamera AI',
      lokasi: json['lokasi']?.toString() ?? 'Pesantren',
      tipe: json['tipe']?.toString() ?? 'rtsp',
      streamUrl: json['stream_url']?.toString() ?? '',
      status: json['status']?.toString() ?? 'active',
      fps: (json['fps'] as num?)?.toDouble() ?? 25.0,
      isActive: json['is_active'] ?? true,
    );
  }

  bool get isOnline => status.toLowerCase() == 'active' || status.toLowerCase() == 'online';
}

class AuditLogModel {
  final String id;
  final String action;
  final String? entityType;
  final String? entityId;
  final String detail;
  final String createdAt;
  final int? userId;
  final String? ipAddress;

  const AuditLogModel({
    required this.id,
    required this.action,
    this.entityType,
    this.entityId,
    required this.detail,
    required this.createdAt,
    this.userId,
    this.ipAddress,
  });

  factory AuditLogModel.fromJson(Map<String, dynamic> json) {
    return AuditLogModel(
      id: json['id']?.toString() ?? '',
      action: json['action']?.toString() ?? 'SYSTEM_EVENT',
      entityType: json['entity_type']?.toString(),
      entityId: json['entity_id']?.toString(),
      detail: json['detail']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
      userId: json['user_id'] as int?,
      ipAddress: json['ip_address']?.toString(),
    );
  }
}

