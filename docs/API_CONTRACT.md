# Kontrak REST API — Sistem Absensi SMPN 292

Base URL lokal: `http://localhost:3000/api`  
Base URL produksi: `https://<backend-project>.vercel.app/api`

Seluruh response menggunakan amplop JSON seragam:
```json
// Sukses
{ "success": true, "data": { ... }, "message": "..." }

// Gagal
{ "success": false, "error": { "code": "ERROR_CODE", "message": "Pesan ramah pengguna" } }
```

Autentikasi menggunakan header:
`Authorization: Bearer <access_token>`

Catatan keamanan utama:
- Seluruh waktu menggunakan zona server **`Asia/Jakarta` (WIB)**.
- Jarak `jarakMeter` dan `radiusMeter` (70 m) **tidak pernah dikirim** ke role `SISWA` (`BR-05`).
- Permintaan mutasi absensi & pengajuan foto mendukung `kunciPermintaan` (UUID idempotency key) untuk mencegah duplikasi akibat kirim ulang jaringan (`FR-20`).

---

## 1. Utilitas Sistem
| Method | Endpoint | Akses | Deskripsi |
| :--- | :--- | :--- | :--- |
| `GET` | `/health` | Publik | Health check backend & koneksi database (HTTP `200` saat DB siap, HTTP `503` `DB_UNAVAILABLE` saat database tidak terjangkau) |
| `GET` | `/app-version` | Publik | Versi minimum & terbaru APK beserta link download |

---

## 2. Autentikasi (`UC-01`)
| Method | Endpoint | Akses | Body / Params |
| :--- | :--- | :--- | :--- |
| `POST` | `/auth/login` | Publik | `{ username, password, deviceId? }` — Untuk `SISWA`, jika `deviceId` dikirim dan belum terikat akan diikat; jika berbeda dengan perangkat terdaftar ditolak `DEVICE_MISMATCH`. |
| `GET` | `/auth/me` | Semua role login | Profil pengguna, cakupan kelas (`kelasId` / `adminKelasIds`), dan status `deviceBound`. |
| `POST` | `/auth/fcm-token` | Semua role login | `{ fcmToken }` — Memperbarui token push notification perangkat. |
| `POST` | `/auth/logout` | Semua role login | Mencabut token sesi aktif (`tokenVersion` dinaikkan) dan mengosongkan `fcmToken`. |

---

## 3. Absensi GPS, Riwayat, & Ekspor (`UC-02`, `UC-06`, `UC-10`)
| Method | Endpoint | Akses | Body / Params & Aturan |
| :--- | :--- | :--- | :--- |
| `POST` | `/absensi/gps` | `SISWA` | `{ latitude, longitude, akurasi, isMocked, kunciPermintaan, deviceId? }` (`isMocked` wajib dikirim eksplisit; `deviceId` diambil dari klaim JWT perangkat terikat) — Cek hari efektif, waktu `<= 07:00:00` WIB, `isMocked == false`, `akurasi <= ambangAkurasiGPS`, jarak Haversine `<= radiusMeter`, status `BELUM_ABSEN`, dan tidak ada pengajuan aktif. Mengembalikan `{ status, jamAbsen, metode, lokasiValid: true }` tanpa jarak/radius. |
| `GET` | `/absensi/riwayat` | `SISWA` | `?bulan=YYYY-MM` (opsional). Mengembalikan tanggal, `jamAbsen` (null jika belum disahkan/PENDING), `status`, `metode`, serta status `pengajuanFoto` (`PENDING/APPROVED/REJECTED`), `waktuPengajuan`, `waktuKeputusan`, dan `catatanKeputusan`. |
| `GET` | `/absensi/ekspor` | `WALI_KELAS` | `?tanggalMulai=YYYY-MM-DD&tanggalAkhir=YYYY-MM-DD` — Validasi rentang inklusif `<= 31` hari (`BR-12`). Mengembalikan file `.xlsx` dengan kolom: `Tanggal, NIS, Nama, Kelas, Jam Absen, Status, Metode Absensi, Status Pengajuan Foto` (tanpa foto/tautan foto). |

---

## 4. Storage Upload URL & Pengajuan Foto (`UC-12`, `UC-13`)
| Method | Endpoint | Akses | Deskripsi |
| :--- | :--- | :--- | :--- |
| `POST` | `/storage/signed-upload` | `SISWA` | `{ jenis: "FOTO_ABSEN" \| "LAMPIRAN_IZIN", contentType, fileName }` — Menghasilkan `path` privat dan Supabase signed upload URL (berlaku ~2 jam dari Supabase Storage) untuk upload langsung dari client. |
| `POST` | `/pengajuan-foto` | `SISWA` | `{ fotoPath, alasan, kunciPermintaan, latitude?, longitude?, akurasi? }` — Cek hari efektif, `<= 07:00:00` WIB, `BELUM_ABSEN`, tanpa proses aktif lain. Menyimpan `PENDING` dengan `waktuPengajuan` server WIB. Jam absen tetap kosong. |
| `GET` | `/pengajuan-foto` | `WALI_KELAS`, `ADMIN` | `?status=PENDING\|APPROVED\|REJECTED&tanggal=YYYY-MM-DD` — Otomatis difilter ke kelas wali kelas atau `AdminPenugasanKelas`. |
| `GET` | `/pengajuan-foto/:id` | `SISWA` (pemilik), `WALI_KELAS`, `ADMIN` (sesuai kelas) | Mengembalikan detail pengajuan dan `fotoSignedUrl` berumur 5 menit. Akses lintas kelas ditolak `403`. |
| `PATCH` | `/pengajuan-foto/:id/keputusan` | `WALI_KELAS`, `ADMIN` (sesuai kelas) | `{ keputusan: "APPROVED" \| "REJECTED", catatanKeputusan? }` — Transaksi atomik + row lock `FOR UPDATE`. `APPROVED` memakai `waktuPengajuan` server untuk `HADIR`/`TELAT`; `REJECTED` mewajibkan `catatanKeputusan` dan menerapkan `BR-16`. |

---

## 5. Pengajuan Sakit/Izin (`UC-03`, `UC-04`, `UC-08`)
| Method | Endpoint | Akses | Deskripsi |
| :--- | :--- | :--- | :--- |
| `POST` | `/pengajuan` | `SISWA` | `{ jenis: "SAKIT"\|"IZIN", alasan, lampiran: [{ jenisBukti, namaFile, path }] }` — Cek hari efektif, `<= 07:30:00` WIB, status `BELUM_ABSEN` atau `ALPA`, tanpa proses aktif lain (`BR-15`). |
| `GET` | `/pengajuan` | `SISWA` (milik sendiri), `WALI_KELAS` (kelasnya) | `?status=PENDING&tanggal=YYYY-MM-DD` |
| `GET` | `/pengajuan/:id` | `SISWA` (pemilik), `WALI_KELAS` (kelasnya) | Detail pengajuan beserta `signedUrl` lampiran. |
| `PATCH` | `/pengajuan/:id/keputusan` | `WALI_KELAS` | `{ keputusan: "APPROVED" \| "REJECTED", catatanKeputusan? }` — `APPROVED` mengubah `BELUM_ABSEN`/`ALPA` menjadi `SAKIT`/`IZIN`; `REJECTED` menerapkan `BR-16` + `AuditLog`. |

---

## 6. Laporan Kendala Absensi (`UC-05`, `UC-09`, `FR-15`)
| Method | Endpoint | Akses | Deskripsi |
| :--- | :--- | :--- | :--- |
| `POST` | `/kendala` | `SISWA`, `WALI_KELAS` | Siswa: `{ jenisKendala, keterangan, pesanError?, latitude?, longitude?, akurasi? }`. Wali Kelas (atas nama siswa tanpa HP): wajib sertakan `siswaId`. |
| `GET` | `/kendala` | `SISWA` (milik sendiri), `WALI_KELAS` (kelasnya) | `?status=BARU&tanggal=YYYY-MM-DD` |
| `PATCH` | `/kendala/:id/tindaklanjut` | `WALI_KELAS` | `{ aksi: "CATAT_PENGGANTI" \| "TOLAK", statusPengganti?: "HADIR"\|"TELAT"\|"SAKIT"\|"IZIN", alasan }` — Alasan wajib diisi; `CATAT_PENGGANTI` mencatat `DICATAT_WALI_KELAS` + `AuditLog`; `TOLAK` menerapkan `BR-16`. |

---

## 7. Dashboard & Data Lokasi GPS (`UC-07`, `UC-11`)
| Method | Endpoint | Akses | Deskripsi |
| :--- | :--- | :--- | :--- |
| `GET` | `/dashboard/kelas` | `WALI_KELAS` | `?tanggal=YYYY-MM-DD` — Rekap 6 status kehadiran terpisah dari hitungan antrean `fotoPending`, `izinPending`, dan `kendalaBaru`, serta daftar siswa kelasnya. |
| `GET` | `/dashboard/sekolah` | `OPERATOR`, `KEPALA_SEKOLAH`, `WAKIL_KEPALA_SEKOLAH` | `?tanggal=YYYY-MM-DD` — Rekap kehadiran lintas 6 kelas untuk monitoring sekolah. |
| `GET` | `/lokasi-gps` | `WALI_KELAS` (kelasnya), `OPERATOR`, `KEPALA_SEKOLAH`, `WAKIL_KEPALA_SEKOLAH` | `?tanggal=YYYY-MM-DD&kelasId=&siswaId=&limit=&cursorId=` — Mengembalikan titik koordinat dalam masa retensi 1 bulan + `nextCursorId` untuk paginasi + `konfigurasiPeta` (pusat sekolah & radius untuk peta Web/Wali Kelas) dan flag `expiredByRetention` bila tanggal > 1 bulan. |
| `GET` | `/notifikasi` | Semua role login | Daftar notifikasi terbaru pengguna. |
| `PATCH` | `/notifikasi/:id/baca` | Semua role login | Menandai notifikasi telah dibaca. |

---

## 8. Master Data Operator (Tambahan Nilai Guna Web Operator)
Seluruh endpoint di bawah hanya dapat diakses role `OPERATOR`:
- `GET/POST /master/kelas`
- `GET/POST /master/siswa`, `POST /master/siswa/:id/reset-device` (melepas ikatan HP lama saat siswa ganti/reset HP)
- `GET/POST/DELETE /master/admin-penugasan`
- `GET/POST/DELETE /master/hari-libur`
- `GET/PUT /master/konfigurasi` (koordinat sekolah, radius, batas jam, ambang akurasi GPS, retensi)
- `GET /master/audit-log`

---

## 9. Penjadwal Otomatis / Cron (`FR-07`, `FR-13`)
Wajib mengirim header `Authorization: Bearer <CRON_SECRET>`:
- `POST /cron/init-harian` — Jalankan pukul `05:30` WIB. Membuat baris `BELUM_ABSEN` pada hari efektif.
- `POST /cron/tetapkan-alpa` — Jalankan pukul `07:05` WIB (setelah lewat `batasAlpa` `07:00:00`). Mengubah `BELUM_ABSEN` -> `ALPA` hanya jika tidak ada pengajuan sakit/izin `PENDING`, foto `PENDING`, atau kendala `BARU`.
- `POST /cron/retensi-harian` — Jalankan pukul `00:30` WIB. Menghapus `LokasiGPS` > `retensiGPSBulan` dan foto privat > `retensiFotoBulan`.

---
## Tambahan hasil audit keamanan

| Method & Path | Role | Keterangan |
| :-- | :-- | :-- |
| `POST /api/auth/change-password` | semua (login) | Body `{passwordLama, passwordBaru}`. Mengembalikan `accessToken` baru; token lama dicabut. Wajib bila `mustChangePassword=true` (endpoint lain menjawab 403 `PASSWORD_CHANGE_REQUIRED`). |
| `PATCH /api/master/pengguna/:id/status` | OPERATOR | Body `{isActive, alasan}`. Soft delete/aktifkan akun; mencabut sesi. Tercatat di audit log. |
| `POST /api/master/pengguna/:id/reset-password` | OPERATOR | Body `{alasan}`. Mengembalikan `temporaryPassword` (sekali tampil). |
| `PATCH /api/master/siswa/:id/kelas` | OPERATOR | Body `{kelasId, alasan}`. Pindah/naik kelas. |
| `GET /api/absensi/ekspor-sekolah?tanggalMulai&tanggalAkhir[&kelasId]` | OPERATOR, KEPALA_SEKOLAH, WAKIL_KEPALA_SEKOLAH | Excel. Seluruh sekolah maks. 8 hari; per kelas maks. 31 hari. |

Perubahan perilaku: login murid dari aplikasi mengikat 1 perangkat ke 1 akun (`DEVICE_ALREADY_USED`); `POST /api/absensi/gps` wajib dari perangkat terikat (`DEVICE_REQUIRED` / `DEVICE_MISMATCH`); respons login/`/auth/me` memuat `mustChangePassword`; login gagal 5× mengunci akun 15 menit (`ACCOUNT_LOCKED`); `POST /api/storage/signed-upload` memuat `maxBytes` dan menolak ekstensi di luar jpg/jpeg/png/webp/pdf; pengajuan memverifikasi berkas di storage (`UPLOAD_NOT_FOUND` / `UPLOAD_TOO_LARGE` / `UPLOAD_INVALID_TYPE`).
