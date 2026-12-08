# BUBU - Aplikasi Pengenalan Huruf Vokal (A, I, U, E, O)

Anggota Kelompok:
1. Nasywa Qonita Ramadhani Han (244107020170)
2. Tiara Febrianie (244107020097)

## Tentang Project
BUBU adalah aplikasi edukasi berbasis mobile untuk membantu anak usia 4–6 tahun mengenal huruf vokal (A, I, U, E, O) dari tulisan tangan menggunakan Classical Machine Learning (ekstraksi fitur HOG + SVM / Random Forest / KNN).

## Struktur Folder
- `ml/` : script training model (`train_bubu_classical.py`) dan server FastAPI (`api.py`)
- `mobile/bubu_app/` : aplikasi mobile Flutter
- `docs/` : dokumentasi dan hasil pengujian

## Cara Menjalankan

### 1. Training Model (folder `ml/`)
```bash
cd ml
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python train_bubu_classical.py
```

### 2. Jalankan Server API
```bash
uvicorn api:app --host 0.0.0.0 --port 8000
```

### 3. Jalankan Aplikasi Flutter (folder `mobile/bubu_app/`)
```bash
cd mobile/bubu_app
flutter pub get
flutter run
```
Untuk emulator Android gunakan URL default `http://10.0.2.2:8000`. Jika tes di HP langsung, ubah URL lewat tombol settings di kanan atas menjadi IP laptop (misal `http://192.168.1.10:8000`).
