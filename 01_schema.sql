DROP DATABASE IF EXISTS edge_gateway_db;
CREATE DATABASE edge_gateway_db;
USE edge_gateway_db;

-- 1. Tabel Master Zona (Normalisasi 3NF: atribut zona tidak bergantung transitif pada node_id)
CREATE TABLE zones (
    zona_id TINYINT UNSIGNED PRIMARY KEY,
    nama_zona VARCHAR(30) NOT NULL,
    keterangan VARCHAR(100) NOT NULL
) ENGINE=InnoDB;

-- 2. Tabel Master Node (200 sensor sesuai Profil D)
CREATE TABLE nodes (
    node_id TINYINT UNSIGNED PRIMARY KEY,
    zona_id TINYINT UNSIGNED NOT NULL,
    coord_x DECIMAL(5,2) NOT NULL,
    coord_y DECIMAL(5,2) NOT NULL,
    CONSTRAINT fk_node_zona FOREIGN KEY (zona_id) REFERENCES zones(zona_id)
) ENGINE=InnoDB;

-- 3. Tabel Transaksi Pembacaan Sensor (17.280.000 baris/hari)
CREATE TABLE sensor_readings (
    node_id TINYINT UNSIGNED NOT NULL,
    waktu_baca DATETIME NOT NULL,
    suhu_c DECIMAL(4,2) NOT NULL,
    kelembapan_pct DECIMAL(5,2) NOT NULL,
    cahaya_lux DECIMAL(6,1) NOT NULL,
    tegangan_v DECIMAL(4,3) NOT NULL,
    PRIMARY KEY (node_id, waktu_baca),
    CONSTRAINT fk_reading_node FOREIGN KEY (node_id) REFERENCES nodes(node_id)
) ENGINE=InnoDB;

-- 4. Tabel Staging Sementara (untuk memuat data mentah sebelum pembersihan & pemetaan)
CREATE TABLE stg_mote_locs (
    mote_id INT,
    x_loc DECIMAL(6,2),
    y_loc DECIMAL(6,2)
) ENGINE=InnoDB;

CREATE TABLE stg_raw_readings (
    tanggal VARCHAR(12),
    waktu VARCHAR(15),
    epoch INT,
    moteid INT,
    temperature FLOAT,
    humidity FLOAT,
    light FLOAT,
    voltage FLOAT
) ENGINE=InnoDB;