class UserProfile {
  final int id;
  final String nama;
  final String username;
  final String role;
  final int? siswaId;
  final String? nis;
  final int? siswaKelasId;
  final String? siswaNamaKelas;
  final int? waliKelasId;
  final int? waliKelasKelasId;
  final String? waliKelasNamaKelas;
  final List<String> adminKelasNama;
  final bool mustChangePassword;

  const UserProfile({
    required this.id,
    required this.nama,
    required this.username,
    required this.role,
    this.siswaId,
    this.nis,
    this.siswaKelasId,
    this.siswaNamaKelas,
    this.waliKelasId,
    this.waliKelasKelasId,
    this.waliKelasNamaKelas,
    this.adminKelasNama = const [],
    this.mustChangePassword = false,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final siswa = json['siswa'] as Map<String, dynamic>?;
    final wali = json['waliKelas'] as Map<String, dynamic>?;
    final adminKelas = (json['adminKelas'] as List<dynamic>? ?? [])
        .map((e) => (e as Map<String, dynamic>)['namaKelas'].toString())
        .toList();

    return UserProfile(
      id: (json['id'] as num).toInt(),
      nama: json['nama'].toString(),
      username: json['username'].toString(),
      role: json['role'].toString(),
      siswaId: (siswa?['id'] as num?)?.toInt(),
      nis: siswa?['nis']?.toString(),
      siswaKelasId: (siswa?['kelasId'] as num?)?.toInt(),
      siswaNamaKelas: siswa?['namaKelas']?.toString(),
      waliKelasId: (wali?['id'] as num?)?.toInt(),
      waliKelasKelasId: (wali?['kelasId'] as num?)?.toInt(),
      waliKelasNamaKelas: wali?['namaKelas']?.toString(),
      adminKelasNama: adminKelas,
      mustChangePassword: json['mustChangePassword'] == true,
    );
  }

  bool get isOperatorOrPejabat =>
      role == 'OPERATOR' ||
      role == 'KEPALA_SEKOLAH' ||
      role == 'WAKIL_KEPALA_SEKOLAH';
}
