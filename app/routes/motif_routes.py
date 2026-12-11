
import logging
import re
from uuid import UUID

from flask import Blueprint, jsonify, request
from app.config.supabase_client import supabase
from app.services.ai_domain import OUT_OF_DOMAIN_RESPONSE, is_kainara_domain_request

motif_bp = Blueprint("motif", __name__)
logger = logging.getLogger(__name__)

_ASSISTANT_FIELDS = (
    "nama",
    "daerah_asal",
    "deskripsi",
    "sejarah",
    "makna_filosofi",
    "warna_dominan",
)
_ASSISTANT_STOP_WORDS = {
    "ada", "apa", "apakah", "arti", "bagaimana", "cerita", "dengan",
    "dan", "dari", "deskripsi", "di", "info", "informasi", "ini", "itu",
    "jelaskan", "ke", "makna", "motif", "sejarah", "saya", "tentang",
    "yang", "untuk", "warna",
}


# 1. Mengambil seluruh data motif yang sudah dipublikasikan
@motif_bp.route("/api/motifs", methods=["GET"])
def get_motifs():
    try:
        response = (
            supabase.table("motifs")
            .select("*")
            .eq("is_published", True)
            .execute()
        )

        return jsonify({
            "status": "success",
            "message": "Data motif berhasil diambil",
            "data": response.data
        }), 200

    except Exception:
        logger.exception("Gagal mengambil daftar motif")
        return jsonify({
            "status": "error",
            "message": "Terjadi kesalahan saat mengambil data motif"
        }), 500


# 2. Mengambil detail motif berdasarkan ID
@motif_bp.route("/api/motifs/<motif_id>", methods=["GET"])
def get_motif_detail(motif_id):
    try:
        UUID(motif_id)
    except ValueError:
        return jsonify({
            "status": "error",
            "message": "ID motif tidak valid"
        }), 400

    try:
        response = (
            supabase.table("motifs")
            .select("*")
            .eq("id", motif_id)
            .eq("is_published", True)
            .execute()
        )

        if not response.data:
            return jsonify({
                "status": "error",
                "message": "Motif tidak ditemukan"
            }), 404

        return jsonify({
            "status": "success",
            "message": "Detail motif berhasil diambil",
            "data": response.data[0]
        }), 200

    except Exception:
        logger.exception("Gagal mengambil detail motif")
        return jsonify({
            "status": "error",
            "message": "Terjadi kesalahan saat mengambil detail motif"
        }), 500


# 3. Mencari motif berdasarkan nama
@motif_bp.route("/api/motifs/search", methods=["GET"])
def search_motifs():
    try:
        keyword = request.args.get("name", "").strip()

        if not keyword:
            return jsonify({
                "status": "error",
                "message": "Parameter pencarian nama harus diisi"
            }), 400

        response = (
            supabase.table("motifs")
            .select("*")
            .ilike("nama", f"%{keyword}%")
            .eq("is_published", True)
            .execute()
        )

        return jsonify({
            "status": "success",
            "message": "Pencarian motif berhasil",
            "data": response.data
        }), 200

    except Exception:
        logger.exception("Gagal mencari motif")
        return jsonify({
            "status": "error",
            "message": "Terjadi kesalahan saat mencari motif"
        }), 500


@motif_bp.route("/api/motifs/recommend", methods=["GET"])
def recommend_motifs_by_color():
    """Rank published motifs by overlap with an explicitly supplied palette.

    This is a deterministic metadata match, not an AI/skin-tone prediction.
    Colors are repeated query parameters: ?color=emas&color=merah%20marun.
    """
    raw_colors = request.args.getlist("color")
    if not raw_colors:
        raw_colors = request.args.get("colors", "").split(",")

    colors = []
    for raw_color in raw_colors:
        color = " ".join(raw_color.split()).casefold()
        if color and color not in colors:
            colors.append(color)

    if not colors:
        return jsonify({
            "status": "error",
            "message": "Pilih minimal satu warna untuk rekomendasi motif"
        }), 400
    if len(colors) > 8 or any(len(color) > 40 for color in colors):
        return jsonify({
            "status": "error",
            "message": "Jumlah atau panjang warna melebihi batas"
        }), 400

    try:
        response = (
            supabase.table("motifs")
            .select("*")
            .eq("is_published", True)
            .execute()
        )

        ranked = []
        for motif in response.data or []:
            raw_palette = motif.get("warna_dominan")
            if not isinstance(raw_palette, list):
                continue
            motif_colors = {
                " ".join(value.split()).casefold()
                for value in raw_palette
                if isinstance(value, str) and value.strip()
            }
            matched = [color for color in colors if color in motif_colors]
            if matched:
                ranked.append({
                    **motif,
                    "matched_colors": matched,
                    "match_count": len(matched),
                })

        ranked.sort(
            key=lambda motif: (
                -motif["match_count"],
                str(motif.get("nama", "")).casefold(),
            )
        )
        return jsonify({
            "status": "success",
            "message": "Rekomendasi berdasarkan warna berhasil diambil",
            "data": ranked,
        }), 200

    except Exception as error:
        logger.error(
            "Gagal merekomendasikan motif berdasarkan warna (%s)",
            type(error).__name__,
        )
        return jsonify({
            "status": "error",
            "message": "Terjadi kesalahan saat merekomendasikan motif"
        }), 500


@motif_bp.route("/api/assistant/tapis", methods=["POST"])
def tapis_knowledge_assistant():
    """Return a transparent, deterministic answer grounded in published motifs.

    This endpoint is retrieval over public Supabase motif metadata. It is not a
    generative AI agent and does not invent facts beyond matching records.
    """
    payload = request.get_json(silent=True)
    question = payload.get("message") if isinstance(payload, dict) else None
    if not isinstance(question, str) or not question.strip():
        return jsonify({
            "status": "error",
            "message": "Isi pertanyaan pada field message",
        }), 400

    question = question.strip()
    if len(question) > 500:
        return jsonify({
            "status": "error",
            "message": "Pertanyaan maksimal 500 karakter",
        }), 400

    if not is_kainara_domain_request(question):
        return jsonify({
            "status": "success",
            "assistant_type": "domain_refusal",
            "generative": False,
            "answer": OUT_OF_DOMAIN_RESPONSE,
            "data": [],
        }), 200

    terms = {
        term.casefold()
        for term in re.findall(r"[^\W_]+", question, flags=re.UNICODE)
        if len(term) >= 3 and term.casefold() not in _ASSISTANT_STOP_WORDS
    }
    if not terms:
        return jsonify({
            "status": "error",
            "message": "Tambahkan nama motif atau kata kunci yang lebih spesifik",
        }), 400

    try:
        response = (
            supabase.table("motifs")
            .select("*")
            .eq("is_published", True)
            .limit(250)
            .execute()
        )

        ranked = []
        for motif in response.data or []:
            searchable_parts = []
            for field in _ASSISTANT_FIELDS:
                value = motif.get(field)
                if isinstance(value, str):
                    searchable_parts.append(value)
                elif isinstance(value, list):
                    searchable_parts.extend(
                        item for item in value if isinstance(item, str)
                    )

            searchable_text = " ".join(searchable_parts).casefold()
            searchable_terms = set(re.findall(r"[^\W_]+", searchable_text, flags=re.UNICODE))
            matched_terms = sorted(terms & searchable_terms)
            if matched_terms:
                ranked.append((len(matched_terms), motif, matched_terms))

        ranked.sort(
            key=lambda item: (
                -item[0],
                str(item[1].get("nama", "")).casefold(),
            )
        )
        matches = []
        for _score, motif, matched_terms in ranked[:5]:
            source = {
                field: motif[field]
                for field in _ASSISTANT_FIELDS
                if field in motif
            }
            source["id"] = motif.get("id")
            source["matched_terms"] = matched_terms
            matches.append(source)

        if matches:
            answer = (
                f"Saya menemukan {len(matches)} data motif yang relevan di katalog "
                "Tapis KaiNara. Ringkasan di bawah bersumber dari data motif yang "
                "dipublikasikan."
            )
        else:
            answer = (
                "Belum ada data motif terpublikasi yang cocok dengan kata kunci "
                "tersebut. Coba sebutkan nama motif, daerah, makna, atau warna."
            )

        return jsonify({
            "status": "success",
            "assistant_type": "knowledge_based",
            "generative": False,
            "answer": answer,
            "data": matches,
        }), 200
    except Exception as error:
        logger.error(
            "Gagal mencari pengetahuan motif (%s)",
            type(error).__name__,
        )
        return jsonify({
            "status": "error",
            "message": "Data katalog Tapis sementara tidak tersedia",
        }), 503
