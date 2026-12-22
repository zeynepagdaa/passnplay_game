from __future__ import annotations

import hashlib
from pathlib import Path
import re
import sys

DART_SOURCE = Path("lib/engine/builtin_word_pairs.dart")
SQL_OUTPUT = Path("tools/seed_data.sql")
PACK_ID = "builtin_default"

BLOCK_START_RE = re.compile(
    r"const\s+List<List<String>>\s+builtinWordPairsRaw\s*=\s*\["
)
PAIR_RE = re.compile(
    r"^\s*\[\s*'((?:\\'|[^'])*)'\s*,\s*'((?:\\'|[^'])*)'\s*\]\s*,?\s*(?://.*)?$"
)

SECTION_TO_TAG: dict[str, str] = {
    "İçecekler": "yemek",
    "Meyveler ve Kuruyemişler": "yemek",
    "Sebzeler, Bakliyat ve Otlar": "yemek",
    "Baharat, Sos ve Kahvaltılık": "yemek",
    "Yemekler ve Dünya Mutfağı": "yemek",
    "Tatlılar ve Atıştırmalıklar": "yemek",
    "Hayvanlar": "doga",
    "Doğa, Hava Olayları ve Uzay": "doga",
    "Bitkiler ve Doğa Öğeleri": "doga",
    "Coğrafya, Şehirler, Ülkeler ve Mekanlar": "yer",
    "Ev Eşyaları ve Mutfak Gereçleri": "esya",
    "Aletler ve Yapı Malzemeleri": "esya",
    "Ulaşım ve Araçlar": "esya",
    "Giyim, Aksesuar, Kozmetik ve Malzemeler": "esya",
    "Meslekler ve Unvanlar": "insan",
    "İnsan Vücudu, Sağlık ve Duygular": "insan",
    "Spor, Oyun ve Eğlence": "kultur",
    "Sanat, Müzik, Edebiyat ve Medya": "kultur",
    "Teknoloji, Elektronik ve Dijital Dünya": "teknoloji",
    "Ofis, Kırtasiye, Eğitim ve Finans": "genel",
    "Zaman, Kavramlar, Renkler, Şekiller ve Mitoloji": "genel",
}

TR_LOWER_MAP = str.maketrans({
    "I": "ı",
    "İ": "i",
    "Ç": "ç",
    "Ğ": "ğ",
    "Ö": "ö",
    "Ş": "ş",
    "Ü": "ü",
})


def unescape_dart(value: str) -> str:
    return value.replace(r"\'", "'").replace(r'\"', '"').replace(r"\\", "\\")


def normalize_tr(text: str) -> str:
    s = text.strip().translate(TR_LOWER_MAP).lower()
    return re.sub(r"\s+", " ", s)


def stable_pair_id(main_norm: str, spy_norm: str) -> str:
    """İçeriğe bağlı, sıradan BAĞIMSIZ kalıcı kimlik.

    Eski yöntem (`builtin_default:0042`) listedeki sıraya bağlıydı: listeye bir
    çift eklenince ya da çıkarılınca sonraki tüm kimlikler kayıyor, kullanıcının
    `seed_word_overrides` (gizle/düzenle) kayıtları YANLIŞ kelimelere uygulanıyordu.
    Kimlik artık normalize edilmiş "ana|siyah" çiftinin SHA-1 özetidir; liste
    yeniden sıralansa, çift eklense ya da silinse diğer kimlikler değişmez.
    (Bir çiftin kelimesi düzeltilirse kimliği değişir: gizlenmişse tekrar görünür,
    yanlış kelime ASLA gizlenmez.)
    """
    digest = hashlib.sha1(f"{main_norm}|{spy_norm}".encode("utf-8")).hexdigest()[:10]
    return f"{PACK_ID}:{digest}"


def sql_str(text: str) -> str:
    return "'" + text.replace("'", "''") + "'"


def parse_pairs(source: str) -> list[tuple[str, str, str]]:
    match = BLOCK_START_RE.search(source)
    if not match:
        raise ValueError("builtinWordPairsRaw başlangıcı bulunamadı.")

    pairs: list[tuple[str, str, str]] = []
    lines = source[match.end():].splitlines()
    current_tag: str | None = None
    closed = False

    for offset, line in enumerate(lines, start=1):
        stripped = line.strip()
        if not stripped:
            continue
        if stripped.startswith("//"):
            header = stripped[2:].strip()
            if header not in SECTION_TO_TAG:
                raise ValueError(
                    f"Tanımsız kategori başlığı (blok içi satır {offset}): '{header}'"
                )
            current_tag = SECTION_TO_TAG[header]
            continue
        if stripped == "];":
            closed = True
            break
        pair_match = PAIR_RE.match(line)
        if not pair_match:
            raise ValueError(
                f"Beklenmeyen satır biçimi (blok içi satır {offset}): {line}"
            )
        if current_tag is None:
            raise ValueError(
                f"Etiket başlığından önce kelime çifti bulundu (satır {offset}): {line}"
            )
        main_word = unescape_dart(pair_match.group(1)).strip()
        spy_word = unescape_dart(pair_match.group(2)).strip()
        pairs.append((main_word, spy_word, current_tag))

    if not closed:
        raise ValueError("builtinWordPairsRaw kapanış '];' satırı bulunamadı.")
    if not pairs:
        raise ValueError("Hiç kelime çifti okunamadı.")

    return pairs


def validate_pairs(pairs: list[tuple[str, str, str]]) -> None:
    seen_main_keys: dict[tuple[str, str], int] = {}
    seen_all_keys: dict[tuple[str, str], int] = {}
    seen_ids: dict[str, int] = {}

    for idx, (main_w, spy_w, tag) in enumerate(pairs, start=1):
        if not main_w or not spy_w:
            raise ValueError(
                f"Satır {idx}: boş kelime tespit edildi ({main_w!r}, {spy_w!r})."
            )

        main_norm = normalize_tr(main_w)
        spy_norm = normalize_tr(spy_w)

        if main_norm == spy_norm:
            raise ValueError(
                f"Satır {idx}: ana ve siyah kelime aynı ({main_w!r})."
            )

        pair_id = stable_pair_id(main_norm, spy_norm)
        if pair_id in seen_ids:
            raise ValueError(
                f"Satır {idx}: aynı çift (ya da kimlik çakışması) '{main_w} / {spy_w}' "
                f"(çift {seen_ids[pair_id]} ve {idx})."
            )
        seen_ids[pair_id] = idx

        main_key = (main_norm, tag)
        if main_key in seen_main_keys:
            raise ValueError(
                f"Aynı etikette tekrarlanan main_norm '{main_norm}' [{tag}] "
                f"(çift {seen_main_keys[main_key]} ve {idx})."
            )
        seen_main_keys[main_key] = idx

        for term_norm in (main_norm, spy_norm):
            term_key = (term_norm, tag)
            if term_key in seen_all_keys:
                raise ValueError(
                    f"Aynı etikette tekrarlanan terim '{term_norm}' [{tag}] "
                    f"(çift {seen_all_keys[term_key]} ve {idx})."
                )
            seen_all_keys[term_key] = idx


def build_sql(pairs: list[tuple[str, str, str]]) -> str:
    lines = [
        "-- tools/seed_data.sql (tools/generate_seed_sql.py tarafından üretildi)",
        "SET client_encoding = 'UTF8';",
        "BEGIN;",
        "",
        "INSERT INTO word_packs (id, name, description, is_default, sort_order, is_active)",
        "VALUES",
        f"    ({sql_str(PACK_ID)}, 'Genel', 'Varsayılan aile dostu kelime havuzu', TRUE, 0, TRUE)",
        "ON CONFLICT (id) DO NOTHING;",
        "",
        "-- Paketin çiftlerini baştan yükler. Kimlikler içerikten türediği için bu GÜVENLİDİR:",
        "-- aynı çift her zaman aynı kimliği alır (kullanıcı gizle/düzenle kayıtları korunur).",
        f"DELETE FROM word_pairs WHERE pack_id = {sql_str(PACK_ID)};",
        "",
        "INSERT INTO word_pairs (id, pack_id, main_word, spy_word, main_norm, tag, sort_order, legacy_id)",
        "VALUES",
    ]

    for idx, (main_w, spy_w, tag) in enumerate(pairs, start=1):
        legacy_id = f"{PACK_ID}:{idx:04d}"  # eski sıra numaralı kimlik (tek seferlik göç için)
        main_norm = normalize_tr(main_w)
        pair_id = stable_pair_id(main_norm, normalize_tr(spy_w))
        suffix = "," if idx < len(pairs) else ";"
        lines.append(
            f"    ({sql_str(pair_id)}, {sql_str(PACK_ID)}, "
            f"{sql_str(main_w)}, {sql_str(spy_w)}, "
            f"{sql_str(main_norm)}, {sql_str(tag)}, {idx}, {sql_str(legacy_id)}){suffix}"
        )

    lines.extend(["", "COMMIT;", ""])
    return "\n".join(lines)


def main() -> int:
    if not DART_SOURCE.exists():
        print(f"Hata: '{DART_SOURCE}' bulunamadı.", file=sys.stderr)
        return 1

    raw = DART_SOURCE.read_text(encoding="utf-8")
    pairs = parse_pairs(raw)
    validate_pairs(pairs)

    SQL_OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    SQL_OUTPUT.write_text(build_sql(pairs), encoding="utf-8")

    counts: dict[str, int] = {}
    for _, _, tag in pairs:
        counts[tag] = counts.get(tag, 0) + 1

    print(f"Üretildi: {SQL_OUTPUT} ({len(pairs)} çift)")
    for tag, count in sorted(counts.items()):
        print(f"  - {tag}: {count}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())