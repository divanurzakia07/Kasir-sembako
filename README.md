# Kasir Toko Sembako (Android + Firebase)

Starter project Flutter untuk aplikasi kasir toko sembako dengan login, katalog barang, transaksi yang mengurangi stok secara atomik, ringkasan omzet/laba kotor, riwayat transaksi, dan pencatatan pengeluaran.

## Persiapan
1. Install Flutter SDK dan Android Studio.
2. Buat project Firebase di https://console.firebase.google.com/
3. Tambahkan aplikasi Android dengan package name `com.example.kasir_sembako`.
4. Aktifkan **Authentication > Email/Password**.
5. Buat **Cloud Firestore** database.
6. Install FlutterFire CLI, lalu dari folder project jalankan:
   - `dart pub global activate flutterfire_cli`
   - `flutterfire configure`
   Perintah tersebut menghasilkan `lib/firebase_options.dart`. Ubah `main.dart` dari `Firebase.initializeApp()` menjadi `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` dan tambahkan import `firebase_options.dart` bila konfigurasi FlutterFire yang dihasilkan meminta opsi eksplisit.
7. Jalankan `flutter pub get`, lalu `flutter run`.

## Build APK
`flutter build apk --release`
APK akan berada di `build/app/outputs/flutter-apk/app-release.apk`.

Untuk distribusi publik/Play Store, buat dan amankan signing key Android sendiri.

## Koleksi Firestore
- `products`: name, sku, buyPrice, sellPrice, stock, unit
- `sales`: items, total, paid, change, payment, createdAt, cashier
- `expenses`: title, amount, createdAt

## Keamanan wajib sebelum dipakai sungguhan
Atur Firestore Security Rules agar pengguna terautentikasi hanya dapat mengakses data toko miliknya. Project contoh ini belum menerapkan isolasi multi-toko/role admin-kasir, barcode scanner kamera, printer Bluetooth, diskon/pajak, pembelian stok dengan riwayat, ekspor PDF/Excel, maupun backup terjadwal. Jangan membuka Firestore dengan aturan publik. Buat rules dan uji dengan Firebase Emulator sebelum menyimpan data usaha nyata.

## Catatan
Ini adalah kode sumber awal yang dapat dikembangkan dan dibangun menjadi APK setelah Firebase dikonfigurasi. File APK siap instal belum dapat dibuat tanpa konfigurasi Firebase dan proses build/signing di lingkungan Android.
