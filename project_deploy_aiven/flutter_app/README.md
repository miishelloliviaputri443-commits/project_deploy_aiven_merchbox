# MerchBox Flutter App

Aplikasi mobile MerchBox menggunakan API Next.js yang sama dengan versi website.
Banner katalog memakai `assets/merchbox-hero.jpg`, salinan dari banner website `public/merchbox-hero.jpg`. Gambar produk dimuat dari URL yang diberikan API (Cloudinary).

## Menjalankan aplikasi

Pastikan terminal berada di folder `flutter_app`:

```powershell
cd project_deploy_aiven\flutter_app
flutter pub get
flutter run -d chrome
```

Di Windows, jangan jalankan `flutter run -d chrome` dari folder luar `project_deploy_aiven`, dan jangan jalankan dari folder `flutter_app` lama. Untuk Android Emulator, URL API default adalah `http://10.0.2.2:3000`. Flutter Web memakai port API 3000 pada host yang sama, sehingga sesi berbagi cookie dengan website saat keduanya dibuka melalui `localhost` atau `127.0.0.1`.

Atur URL untuk iOS Simulator, perangkat fisik, atau deployment:

```sh
flutter run --dart-define=API_BASE_URL=https://alamat-website-anda
```

Server lokal harus dapat dijangkau dari perangkat. Untuk Android Emulator gunakan `10.0.2.2`; untuk ponsel fisik gunakan IP komputer di jaringan lokal. Gunakan HTTPS untuk server produksi.
