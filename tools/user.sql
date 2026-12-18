-- Her bağlantı açılışında çalıştır:
PRAGMA foreign_keys = ON;

-- 1) Kullanıcının oluşturduğu paketler (ve varsayılan özel kelime paketi)
CREATE TABLE user_word_packs (
    id          TEXT PRIMARY KEY,               -- örn. 'user_default' veya UUID
    name        TEXT NOT NULL,
    created_at  INTEGER NOT NULL,               -- UTC epoch ms
    updated_at  INTEGER NOT NULL
);

-- 2) Kullanıcının eklediği kelime çiftleri
CREATE TABLE user_word_pairs (
    id          TEXT PRIMARY KEY,
    pack_id     TEXT NOT NULL REFERENCES user_word_packs(id) ON DELETE CASCADE,
    main_word   TEXT NOT NULL,
    spy_word    TEXT NOT NULL,
    main_norm   TEXT NOT NULL,
    created_at  INTEGER NOT NULL,
    updated_at  INTEGER NOT NULL,
    UNIQUE (pack_id, main_norm)
);

-- 3) Yerleşik (seed.db) kelimelerdeki kullanıcı düzenleme / gizleme kayıtları (delta katmanı)
-- seed_pair_id ve seed_pack_id, iki ayrı DB arasında FK olmadığı için mantıksal referanstır.
CREATE TABLE seed_word_overrides (
    seed_pair_id TEXT PRIMARY KEY,
    seed_pack_id TEXT NOT NULL,
    action       TEXT NOT NULL CHECK (action IN ('edit', 'hide')),
    main_word    TEXT,
    spy_word     TEXT,
    main_norm    TEXT,
    updated_at   INTEGER NOT NULL,
    CHECK (
        (action = 'hide' AND main_word IS NULL AND spy_word IS NULL AND main_norm IS NULL) OR
        (action = 'edit' AND main_word IS NOT NULL AND spy_word IS NOT NULL AND main_norm IS NOT NULL)
    )
);
CREATE INDEX idx_seed_overrides_pack ON seed_word_overrides(seed_pack_id);

-- 4) Kayıtlı oyuncu grupları
CREATE TABLE player_groups (
    id          TEXT PRIMARY KEY,
    name        TEXT NOT NULL,
    created_at  INTEGER NOT NULL
);

CREATE TABLE player_group_members (
    group_id    TEXT NOT NULL REFERENCES player_groups(id) ON DELETE CASCADE,
    position    INTEGER NOT NULL CHECK (position >= 0),
    name        TEXT NOT NULL,
    PRIMARY KEY (group_id, position)
);

-- 5) Oyuncu istatistikleri
CREATE TABLE player_stats (
    name_key      TEXT PRIMARY KEY,             -- normalizeTr(display_name)
    display_name  TEXT NOT NULL,
    games_played  INTEGER NOT NULL DEFAULT 0,
    game_wins     INTEGER NOT NULL DEFAULT 0,
    rounds_played INTEGER NOT NULL DEFAULT 0,
    total_score   INTEGER NOT NULL DEFAULT 0
);

-- 6) Uygulama ayarları (örn. key='selected_pack_ids', value='["builtin_default"]')
CREATE TABLE app_settings (
    key         TEXT PRIMARY KEY,
    value       TEXT NOT NULL
);

-- 7) Aktif oyun snapshot'ı (tek satır)
CREATE TABLE active_game (
    id             INTEGER PRIMARY KEY CHECK (id = 1),
    schema_version INTEGER NOT NULL,
    updated_at     INTEGER NOT NULL,
    snapshot_json  TEXT NOT NULL
);

-- 8) Yerel kelime şikayetleri (5. Aşama kapsamında)
CREATE TABLE word_reports (
    id           TEXT PRIMARY KEY,
    pack_id      TEXT NOT NULL,
    pair_id      TEXT,
    main_word    TEXT NOT NULL,
    spy_word     TEXT NOT NULL,
    reason       TEXT NOT NULL,
    note         TEXT,
    status       TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'exported')),
    created_at   INTEGER NOT NULL
);