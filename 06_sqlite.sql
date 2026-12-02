-- ============================================================================
-- 06_sqlite.sql
-- Adaptasi Skema Edge Gateway pada SQLite 3 (Embedded Engine)
-- ============================================================================

-- 1. AKTIVASI FITUR WAJIB & PENYETELAN IO UNTUK FLASH SSD
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;          -- Write-Ahead Logging: menekan write amplification pada SSD
PRAGMA synchronous = NORMAL;        -- Keseimbangan ketahanan data & kecepatan tulis edge gateway
PRAGMA cache_size = -65536;         -- Alokasi cache RAM 64 MB

-- ============================================================================
-- 2. SKEMA TABEL TERADAPTASI (WITHOUT ROWID SEBAGAI CLUSTERED INDEX)
-- ============================================================================
DROP TABLE IF EXISTS sensor_readings;
DROP TABLE IF EXISTS nodes;
DROP TABLE IF EXISTS zones;

CREATE TABLE zones (
    zona_id INTEGER PRIMARY KEY,
    nama_zona TEXT NOT NULL,
    deskripsi TEXT
) WITHOUT ROWID;

CREATE TABLE nodes (
    node_id INTEGER PRIMARY KEY,
    zona_id INTEGER NOT NULL,
    coord_x REAL NOT NULL,
    coord_y REAL NOT NULL,
    status_aktif INTEGER NOT NULL DEFAULT 1 CHECK (status_aktif IN (0, 1)),
    FOREIGN KEY (zona_id) REFERENCES zones(zona_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
) WITHOUT ROWID;

-- Tanpa WITHOUT ROWID, SQLite membuat kolom tersembunyi 'rowid' 64-bit dan
-- menjadikan PRIMARY KEY (node_id, waktu_baca) sebagai indeks sekunder terpisah (boros SSD).
-- Dengan WITHOUT ROWID, data disusun terklaster langsung pada B-Tree Primary Key seperti InnoDB.
CREATE TABLE sensor_readings (
    node_id INTEGER NOT NULL,
    waktu_baca TEXT NOT NULL,       -- Format ISO-8601 ('YYYY-MM-DD HH:MM:SS')
    suhu_c REAL NOT NULL CHECK (suhu_c BETWEEN -10.0 AND 85.0),
    kelembapan_pct REAL NOT NULL CHECK (kelembapan_pct BETWEEN 0.0 AND 100.0),
    cahaya_lux REAL NOT NULL CHECK (cahaya_lux >= 0.0),
    tegangan_v REAL NOT NULL CHECK (tegangan_v BETWEEN 1.5 AND 5.5),
    PRIMARY KEY (node_id, waktu_baca),
    FOREIGN KEY (node_id) REFERENCES nodes(node_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE
) WITHOUT ROWID;

-- Indeks sekunder untuk kueri lintas-node berdasarkan waktu dan deteksi baterai lemah
CREATE INDEX idx_sqlite_waktu_suhu ON sensor_readings (waktu_baca, suhu_c);
CREATE INDEX idx_sqlite_tegangan_node ON sensor_readings (tegangan_v, node_id);

-- ============================================================================
-- 3. CONTOH DATA & PEMBUKTIAN ADAPTASI
-- ============================================================================
INSERT INTO zones (zona_id, nama_zona, deskripsi) VALUES
(1, 'Zona Utama (Asli)', 'Area sensor referensi laboratorium');

INSERT INTO nodes (node_id, zona_id, coord_x, coord_y, status_aktif) VALUES
(1, 1, 10.50, 20.25, 1);

INSERT INTO sensor_readings (node_id, waktu_baca, suhu_c, kelembapan_pct, cahaya_lux, tegangan_v) VALUES
(1, '2026-01-01 12:00:00', 25.40, 58.20, 410.0, 3.150),
(1, '2026-01-01 12:00:01', 25.42, 58.15, 412.5, 3.148);

-- ============================================================================
-- 4. CATATAN KETERBATASAN SQLITE DIBANDING MYSQL INNODB (UNTUK ANALISIS)
-- ============================================================================
-- a) Tipe Data Dinamis: SQLite tidak memiliki TINYINT UNSIGNED atau DECIMAL(5,2) tetap;
--    angka disimpan sebagai INTEGER (1-8 byte) atau REAL (8-byte IEEE 754 float).
-- b) Tanpa Manajemen User/Privilege: SQLite berbasis file tunggal sehingga tidak mendukung
--    CREATE USER / GRANT; keamanan bergantung pada izin akses file sistem operasi (chmod/ACL).
-- c) Tanpa Stored Procedure: Tidak ada blok prosedural seperti sp_bersihkan_data_lama;
--    retensi data harus dijalankan oleh skrip eksternal (Python/Cron) menggunakan perintah:
--    DELETE FROM sensor_readings WHERE waktu_baca < '2026-01-01 00:00:00';
-- d) Single-Writer Lock: Meski memakai WAL mode, hanya satu proses yang bisa menulis pada
--    satu waktu (tidak cocok jika ratusan node menulis serentak tanpa antrean/buffer).

SELECT * FROM sensor_readings;