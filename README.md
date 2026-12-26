# Tetes

Aplikasi absensi iPhone dengan GPS dan selfie, dibuat dengan Flutter.

## Fitur

- Check-in hanya bisa dilakukan di dalam radius kantor (bawaan 100 m), lalu selfie.
- Lokasi yang dilaporkan sebagai simulasi oleh iOS langsung ditolak.
- Absen ditandai untuk ditinjau HRD jika satu HP dipakai dua akun, HP-nya baru, atau baru saja ada percobaan dari tempat jauh.
- Pengajuan izin, cuti, dan sakit dengan persetujuan HRD serta saldo cuti.
- Animasi cair dari fragment shader buatan sendiri: satu kumpulan bola yang
  berubah bentuk menjadi gumpalan, cincin, pecahan, dan tanda centang.

## Menjalankan

```
flutter pub get
flutter test
flutter run
```

Akun demo: `budi@tetes.demo`, `dimas@tetes.demo`, dan `hrd@tetes.demo`. Kata sandinya `tetes123`. Semua nama dan data awal fiktif.

## Batasan saat ini

- Data disimpan di HP, belum di server. Aturan absen karena itu belum aman untuk dipakai perusahaan sungguhan.
- Lokasi palsu tidak bisa dicegah sepenuhnya, karena sebagian alat dapat lolos dari penanda simulasi iOS.
- Simulator selalu memakai lokasi simulasi. Uji GPS dan kamera dengan iPhone sungguhan.

## Susunan kode

- `lib/rules.dart`: aturan lokasi, keterlambatan, tanda mencurigakan, dan cuti
- `lib/store.dart`: penyimpanan data
- `lib/gloo.dart` dan `shaders/gloo.frag`: animasi cair
- `lib/screens/`: layar login, absensi, izin, dan HRD
