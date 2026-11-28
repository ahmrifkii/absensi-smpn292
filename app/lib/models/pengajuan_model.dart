class PengajuanFotoQueueItem {
  final int id;
  final String nis;
  final String namaSiswa;
  final String namaKelas;
  final String tanggal;
  final String status;
  final String alasan;
  final String? waktuPengajuan;
  final String? waktuKeputusan;
  final String? catatanKeputusan;
  final String? fotoSignedUrl;

  const PengajuanFotoQueueItem({
    required this.id,
    required this.nis,
    required this.namaSiswa,
    required this.namaKelas,
    required this.tanggal,
    required this.status,
    required this.alasan,
    this.waktuPengajuan,
    this.waktuKeputusan,
    this.catatanKeputusan,
    this.fotoSignedUrl,
  });

  factory PengajuanFotoQueueItem.fromJson(Map<String, dynamic> json) {
    return PengajuanFotoQueueItem(
      id: (json['id'] as num).toInt(),
      nis: json['nis'].toString(),
      namaSiswa: json['namaSiswa'].toString(),
      namaKelas: json['namaKelas'].toString(),
      tanggal: json['tanggal'].toString(),
      status: json['status'].toString(),
      alasan: json['alasan'].toString(),
      waktuPengajuan: json['waktuPengajuan']?.toString(),
      waktuKeputusan: json['waktuKeputusan']?.toString(),
      catatanKeputusan: json['catatanKeputusan']?.toString(),
      fotoSignedUrl: json['fotoSignedUrl']?.toString(),
    );
  }
}
