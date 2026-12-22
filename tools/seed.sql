DROP TABLE IF EXISTS word_pairs;
DROP TABLE IF EXISTS word_packs;

CREATE TABLE word_packs (
    id          TEXT PRIMARY KEY,               -- sabit anahtar: 'builtin_default', 'builtin_kids', 'builtin_halloween'
    name        TEXT NOT NULL,                  -- görünen ad: 'Genel', 'Çocuklar', 'Cadılar Bayramı'
    description TEXT,                           -- ileride paket kartlarında göstermek için opsiyonel
    is_default  BOOLEAN NOT NULL DEFAULT FALSE, -- ilk açılışta seçili gelsin mi? (SQLite'ta 0/1 olur)
    sort_order  INTEGER NOT NULL DEFAULT 0,
    is_active   BOOLEAN NOT NULL DEFAULT TRUE,  -- paketi silmeden yayından kaldırmak için
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE word_pairs (
    id          TEXT PRIMARY KEY,               -- kalıcı, İÇERİKTEN türeyen anahtar: 'builtin_default:<sha1(main_norm|spy_norm)[:10]>'
                                                -- (sıraya bağlı DEĞİL; bkz. tools/generate_seed_sql.py::stable_pair_id)
    pack_id     TEXT NOT NULL REFERENCES word_packs(id) ON DELETE CASCADE,
    main_word   TEXT NOT NULL,
    spy_word    TEXT NOT NULL,
    main_norm   TEXT NOT NULL,                  -- normalizeTr(main_word)
    tag         TEXT NOT NULL DEFAULT 'genel',
    sort_order  INTEGER NOT NULL DEFAULT 0,     -- listedeki görünme sırası (kimlik sırayı artık belirlemez)
    legacy_id   TEXT,                           -- eski sıra numaralı kimlik; yalnızca tek seferlik göç için
    UNIQUE (pack_id, main_norm, tag)
);
CREATE INDEX idx_word_pairs_pack_order ON word_pairs (pack_id, sort_order);
CREATE INDEX idx_word_pairs_legacy ON word_pairs (legacy_id);
