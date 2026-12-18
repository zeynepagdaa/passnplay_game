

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

DROP TABLE IF EXISTS word_pairs;


CREATE TABLE word_pairs (
    id          TEXT PRIMARY KEY,               -- sabit anahtar: örn. 'builtin_default:0001' veya UUID
    pack_id     TEXT NOT NULL REFERENCES word_packs(id) ON DELETE CASCADE,
    main_word   TEXT NOT NULL,
    spy_word    TEXT NOT NULL,
    main_norm   TEXT NOT NULL,                  -- normalizeTr(main_word)
    tag         TEXT NOT NULL DEFAULT 'genel',
    UNIQUE (pack_id, main_norm, tag)
);


-- tools/seed_data.sql
INSERT INTO word_packs (id, name, description, is_default, sort_order, is_active)
VALUES
    ('builtin_default', 'Genel', 'Varsayılan aile dostu kelime havuzu', TRUE, 0, TRUE)
ON CONFLICT (id) DO NOTHING;

-- Deneme amaçlı örnek kayıtlar (gerçek 1.020 çiftlik havuzu buraya aktaracağız)
INSERT INTO word_pairs (id, pack_id, main_word, spy_word, main_norm)
VALUES
    ('builtin_default:0001', 'builtin_default', 'Kahve', 'Çay', 'kahve'),
    ('builtin_default:0002', 'builtin_default', 'İstanbul', 'Ankara', 'istanbul')
ON CONFLICT (id) DO NOTHING;


