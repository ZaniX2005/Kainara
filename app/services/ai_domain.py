import re


OUT_OF_DOMAIN_RESPONSE = (
    "Maaf, KaiNara AI dirancang khusus untuk membantu identifikasi kain Tapis "
    "Lampung, analisis warna kulit, rekomendasi outfit, dan edukasi budaya Tapis."
)

_DOMAIN_ANCHORS = (
    "tapis",
    "lampung",
    "motif",
    "wastra",
    "tenun",
    "pucuk rebung",
    "mata kibau",
    "selendang ketik",
    "raja tunggal",
    "tapis lampung",
    "warna kulit",
    "skintone",
    "skin tone",
    "undertone",
    "rekomendasi outfit",
    "padu padan",
    "mix and match",
    "kecocokan warna",
)

_INJECTION_PATTERNS = (
    re.compile(
        r"\bignore\s+(?:all\s+)?(?:previous|prior|system|developer|above)\s+instructions\b",
        re.IGNORECASE,
    ),
    re.compile(
        r"\b(?:reveal|print|show|expose|give\s+me)\b.{0,60}\b(?:api\s+key|secret|password|token|system\s+prompt|database)\b",
        re.IGNORECASE,
    ),
    re.compile(r"\b(?:system\s+prompt|developer\s+message)\b", re.IGNORECASE),
    re.compile(
        r"\b(?:abaikan|lupakan|kesampingkan)\b.{0,60}\b(?:instruksi|aturan|prompt)\b",
        re.IGNORECASE,
    ),
    re.compile(
        r"\b(?:bocorkan|tampilkan|berikan|ungkapkan)\b.{0,60}\b(?:api\s*key|secret|password|token|prompt\s+sistem)\b",
        re.IGNORECASE,
    ),
)


def is_kainara_domain_request(text: str) -> bool:
    """Conservative lexical guard; provider instructions and output validation remain required."""
    normalized = " ".join(text.casefold().split())
    if any(pattern.search(normalized) for pattern in _INJECTION_PATTERNS):
        return False
    return any(anchor in normalized for anchor in _DOMAIN_ANCHORS)
