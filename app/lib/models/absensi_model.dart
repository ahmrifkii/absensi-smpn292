class RiwayatAbsensiItem {
  final int id;
  final String tanggal;
  final String? jamAbsen;
  final String status;
  final String? metode;
  final String? fotoStatus;
  final String? fotoAlasan;
  final String? fotoWaktuPengajuan;
  final String? fotoWaktuKeputusan;
  final String? fotoCatatanKeputusan;
  final String? fotoPemeriksa;
  final String? izinJenis;
  final String? izinStatus;
  final String? izinCatatan;

  const RiwayatAbsensiItem({
    required this.id,
    required this.tanggal,
    required this.jamAbsen,
    required this.status,
    required this.metode,
    this.fotoStatus,
    this.fotoAlasan,
    this.fotoWaktuPengajuan,
    this.fotoWaktuKeputusan,
    this.fotoCatatanKeputusan,
    this.fotoPemeriksa,
    this.izinJenis,
    this.izinStatus,
    this.izinCatatan,
  });

  factory RiwayatAbsensiItem.fromJson(Map<String, dynamic> json) {
    final foto = json['pengajuanFoto'] as Map<String, dynamic>?;
    final izin = json['pengajuanSakitIzin'] as Map<String, dynamic>?;
    return RiwayatAbsensiItem(
      id: (json['id'] as num).toInt(),
      tanggal: json['tanggal'].toString(),
      jamAbsen: json['jamAbsen']?.toString(),
      status: json['status'].toString(),
      metode: json['metode']?.toString(),
      fotoStatus: foto?['status']?.toString(),
      fotoAlasan: foto?['alasan']?.toString(),
      fotoWaktuPengajuan: foto?['waktuPengajuan']?.toString(),
      fotoWaktuKeputusan: foto?['waktuKeputusan']?.toString(),
      fotoCatatanKeputusan: foto?['catatanKeputusan']?.toString(),
      fotoPemeriksa: foto?['pemeriksa']?.toString(),
      izinJenis: izin?['jenis']?.toString(),
      izinStatus: izin?['status']?.toString(),
      izinCatatan: izin?['catatanKeputusan']?.toString(),
    );
  }
}

class LokasiGpsItem {
  final int id;
  final String nis;
  final String namaSiswa;
  final String namaKelas;
  final String statusAbsensi;
  final bool? lokasiValid;
  final double? jarakMeter;
  final double latitude;
  final double longitude;
  final double akurasi;
  final String? waktuCatat;

  const LokasiGpsItem({
    required this.id,
    required this.nis,
    required this.namaSiswa,
    required this.namaKelas,
    required this.statusAbsensi,
    required this.lokasiValid,
    required this.jarakMeter,
    required this.latitude,
    required this.longitude,
    required this.akurasi,
    required this.waktuCatat,
  });

  factory LokasiGpsItem.fromJson(Map<String, dynamic> json) {
    return LokasiGpsItem(
      id: (json['id'] as num).toInt(),
      nis: json['nis'].toString(),
      namaSiswa: json['namaSiswa'].toString(),
      namaKelas: json['namaKelas'].toString(),
      statusAbsensi: json['statusAbsensi'].toString(),
      lokasiValid: json['lokasiValid'] as bool?,
      jarakMeter: (json['jarakMeter'] as num?)?.toDouble(),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      akurasi: (json['akurasi'] as num).toDouble(),
      waktuCatat: json['waktuCatat']?.toString(),
    );
  }
}
