# Merchandise Delivery — project_deploy_aiven
Website MerchBox menggunakan Next.js untuk halaman toko, autentikasi, panel maker, dan API yang terhubung ke Aiven MySQL.

1. Jalankan schema.sql di Aiven MySQL.
2. Salin .env.local.example menjadi .env.local dan isi data koneksi Aiven. Aplikasi menerima nama variabel `MYSQL_HOST`, `MYSQL_PORT`, `MYSQL_USER`, `MYSQL_PASSWORD`, `MYSQL_DATABASE`, atau alias `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_DATABASE`.
   Untuk verifikasi sertifikat, isi `MYSQL_CA_CERT` dan gunakan `MYSQL_SSL_REJECT_UNAUTHORIZED=true`. Tanpa CA, aplikasi memakai mode kompatibilitas Aiven dengan verifikasi sertifikat dimatikan.
3. Jalankan `npm install` lalu `npm run dev`.
4. Untuk rilis, jalankan `npm run build` lalu `npm start`. Halaman website dan API berjalan dari aplikasi Next.js yang sama.

CRUD produk: GET/POST /api/products dan GET/PUT/DELETE /api/products/:id.
Database produk mendukung kategori `Gantungan Kunci` dan `Pin`. Form dan API memvalidasi agar hanya dua kategori ini yang dapat digunakan.
Edit produk disimpan langsung ke MySQL Aiven melalui endpoint `PUT /api/products/:id`, sehingga tetap tersimpan setelah server direstart. Menjalankan ulang schema tidak menimpa data produk yang sudah ada.
Autentikasi pengguna tersedia melalui POST `/api/auth/register`, POST `/api/auth/login`, POST `/api/auth/logout`, dan GET `/api/auth/me`. Password disimpan sebagai hash, sedangkan login disimpan dalam cookie bertanda tangan menggunakan `AUTH_SECRET`.
Endpoint register dan login juga mengembalikan token Bearer bertanda tangan di `data.token` untuk pengujian API di Postman. Gunakan tab **Authorization → Bearer Token** dan tempel token tersebut; token berlaku 7 hari. Role selalu diperiksa dari database, sehingga token pengguna tidak dapat dipakai untuk operasi admin. Browser tetap menggunakan cookie sesi HttpOnly secara otomatis.

## Toko dan permintaan pengguna

- Jalankan ulang `schema.sql` untuk menambahkan status publikasi, tabel pesanan, reservasi keranjang, dan kotak masuk permintaan.
- Promosikan akun pengelola secara eksplisit di MySQL dengan `UPDATE users SET role='admin' WHERE email='email-pengelola-anda';`. Pendaftaran publik selalu membuat role `customer`; `ADMIN_EMAIL` hanya dipakai untuk email notifikasi dan tidak memberikan hak admin. Jangan jadikan pendaftaran publik sebagai cara memberikan akses admin.
- Jika `ADMIN_EMAIL` diatur, form permintaan juga membuka aplikasi email pengguna dengan pesan yang sudah disiapkan.
- Pengunjung dapat melihat barang tayang dengan stok; pengguna login dapat membuat pesanan yang menahan stok dan berstatus menunggu konfirmasi admin.
- Stok produk langsung dikurangi di database saat barang masuk keranjang dan dikembalikan saat barang dikeluarkan atau pengguna logout. Reservasi otomatis kedaluwarsa setelah dua jam; stok yang kedaluwarsa dilepas saat katalog/keranjang dimuat.
- Admin otomatis diarahkan ke `/maker`; akun pengguna diarahkan ke `/shop`. URL lama `/admin` mengarah ke panel maker. Admin dapat mengedit, menghapus, dan mengatur status publikasi produk, serta meninjau notifikasi permintaan barang.
- Form “Minta barang” menyimpan nama, email, barang, dan pesan ke kotak masuk notifikasi panel admin. Jika `ADMIN_EMAIL` diatur, aplikasi email pengguna juga dibuka dengan pesan yang sudah disiapkan. Pesan tersimpan di aplikasi walaupun email tidak dikirim.
- Pengelola dapat menayangkan atau menyimpan produk sebagai draft dari panel maker di `/maker`. Produk baru secara default berupa draft.

## Aplikasi mobile Flutter

Proyek Flutter ada di folder `flutter_app/` dan menggunakan API serta akun yang sama dengan website. Aplikasi mobile mendukung katalog, login/registrasi, keranjang, checkout, dan request barang.

1. Pastikan website Next.js dan API berjalan (`npm run dev` dari folder proyek ini).
2. Jalankan `cd flutter_app` lalu `flutter run` untuk Android Emulator. URL API default emulator adalah `http://10.0.2.2:3000`.
3. Untuk iOS Simulator, perangkat fisik, atau server yang sudah di-deploy, jalankan dengan URL API yang dapat dijangkau perangkat:
   `flutter run --dart-define=API_BASE_URL=https://alamat-website-anda`
   Untuk perangkat fisik di jaringan lokal, gunakan alamat IP komputer yang menjalankan Next.js, misalnya `http://192.168.1.10:3000`, dan pastikan perangkat serta komputer berada di jaringan yang sama.

Gunakan HTTPS untuk server produksi. Build Android dan iOS dilakukan dari folder `flutter_app/` menggunakan `flutter build apk` atau `flutter build ios`.
