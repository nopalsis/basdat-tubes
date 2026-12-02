# Sistem Basis Data IoT Edge Gateway (`edge_gateway_db`)

Perancangan dan evaluasi basis data relasional untuk perangkat _IoT Edge Gateway_ dengan 200 node sensor (1 bacaan/detik per node = **17.280.000 baris/hari**) pada perangkat keras terbatas (**SSD 64 GB**).

---

## 1. Struktur Berkas Proyek

- `01_schema.sql` — Definisi skema ternormalisasi (3NF), pemilihan tipe data hemat _byte_ (`SMALLINT UNSIGNED`, `DECIMAL`), serta _Clustered Primary Key_ `(node_id, waktu_baca)`.
- `02_load.sql` — Pemuatan data referensi (`zones`, `nodes`) dan pemuatan data telemetri `sensor_readings` sebanyak 17.280.000 baris (`LOAD DATA LOCAL INFILE`).
- `03_workload.sql` — Pengujian 5 kueri operasional _baseline_ sebelum optimasi indeks menggunakan `EXPLAIN ANALYZE`.
- `03b_indexes.sql` — Pembuatan _composite covering index_ (`idx_waktu_suhu`, `idx_tegangan_node`), analisis pertumbuhan ruang SSD, dan pengujian ulang kueri.
- `04_security.sql` — Implementasi kontrol akses berbasis peran (_Least Privilege_) untuk `sensor_ingest`, `dashboard_viewer`, dan `gateway_admin` beserta _view_ terbatas `v_monitoring_publik`.
- `05_objects.sql` — Pembuatan _View_ agregasi (`v_ringkasan_zona`), _Trigger_ validasi anomali sensor (`trg_validasi_sensor_before_insert`), dan _Stored Procedure_ retensi _rolling window_ (`sp_bersihkan_data_lama`).
- `06_sqlite.sql` — Adaptasi skema untuk mesin _embedded_ SQLite 3 menggunakan `WITHOUT ROWID` dan `PRAGMA journal_mode = WAL`, beserta analisis keterbatasannya dibanding MySQL InnoDB.

---

## 2. Urutan Eksekusi (MySQL 8.0+ / Laragon)

Pastikan opsi `--local-infile=1` aktif saat memuat dataset pada tahap kedua:

```bash
mysql -u root < 01_schema.sql
mysql --local-infile=1 -u root < 02_load.sql
mysql -u root < 03_workload.sql > hasil_workload_sebelum.txt 2>&1
mysql -u root < 03b_indexes.sql > hasil_workload_sesudah.txt 2>&1
mysql -u root < 04_security.sql > hasil_security.txt 2>&1
mysql -u root < 05_objects.sql > hasil_objects.txt 2>&1
```
