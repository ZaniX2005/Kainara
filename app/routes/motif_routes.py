
from flask import Blueprint, jsonify, request
from app.config.supabase_client import supabase

motif_bp = Blueprint("motif", __name__)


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

    except Exception as e:
        return jsonify({
            "status": "error",
            "message": str(e)
        }), 500


# 2. Mengambil detail motif berdasarkan ID
@motif_bp.route("/api/motifs/<motif_id>", methods=["GET"])
def get_motif_detail(motif_id):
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

    except Exception as e:
        return jsonify({
            "status": "error",
            "message": str(e)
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

    except Exception as e:
        return jsonify({
            "status": "error",
            "message": str(e)
        }), 500
