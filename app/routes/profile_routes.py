
from flask import Blueprint, jsonify, request
from datetime import datetime, timezone
import logging

from app.config.supabase_client import create_user_client


# =========================================================
# KONFIGURASI
# =========================================================

profile_bp = Blueprint("profile", __name__)

logger = logging.getLogger(__name__)


# =========================================================
# HELPER: FORMAT RESPONSE
# =========================================================

def success_response(message, data=None, status_code=200):
    return jsonify({
        "status": "success",
        "message": message,
        "data": data
    }), status_code


def error_response(message, status_code=400):
    return jsonify({
        "status": "error",
        "message": message
    }), status_code


# =========================================================
# HELPER: AUTENTIKASI PENGGUNA
# =========================================================

def get_authenticated_user():
    """
    Mengambil dan memvalidasi access token Supabase
    dari Authorization Bearer Token.
    """

    auth_header = request.headers.get("Authorization", "")

    # Memeriksa keberadaan Authorization Header
    if not auth_header:
        logger.warning("Authorization header tidak ditemukan")
        return None

    # Memisahkan skema Bearer dan token
    scheme, separator, token = auth_header.partition(" ")

    if not separator or scheme.lower() != "bearer":
        logger.warning("Format Authorization header tidak valid")
        return None

    token = token.strip()

    if not token:
        logger.warning("Access token kosong")
        return None

    try:
        # Validasi token langsung melalui Supabase Auth
        # Isolate Auth and PostgREST state to this request. The same verified
        # JWT is used for profile queries so database RLS remains in effect.
        request.supabase_client = create_user_client(token)
        response = request.supabase_client.auth.get_user(token)

        user = response.user

        if user is None:
            logger.warning("Supabase tidak mengembalikan data user")
            return None

        logger.info("Autentikasi pengguna berhasil")

        return user

    except Exception as error:
        # Never log the token, provider response body, or exception traceback.
        logger.warning(
            "Gagal memvalidasi token Supabase (%s)",
            type(error).__name__,
        )
        return None


# =========================================================
# HELPER: MENGAMBIL PROFIL PENGGUNA
# =========================================================

def get_profile_by_user_id(user_id):
    """
    Mengambil data profil berdasarkan ID pengguna
    yang sudah terverifikasi oleh Supabase Auth.
    """

    response = (
        request.supabase_client.table("profiles")
        .select("*")
        .eq("id", user_id)
        .maybe_single()
        .execute()
    )

    return response.data if response is not None else None


# =========================================================
# 1. GET PROFILE
# Mengambil profil pengguna yang sedang login
# =========================================================

@profile_bp.route("/api/profile/me", methods=["GET"])
def get_my_profile():

    try:
        # Memvalidasi pengguna
        user = get_authenticated_user()

        if not user:
            return error_response(
                "Token tidak valid atau belum login",
                401
            )

        # Mengambil profil dari tabel profiles
        profile = get_profile_by_user_id(user.id)

        if not profile:
            return error_response(
                "Profil pengguna tidak ditemukan",
                404
            )

        return success_response(
            "Profil pengguna berhasil diambil",
            profile,
            200
        )

    except Exception as error:
        logger.error(
            "Terjadi kesalahan saat mengambil profil (%s)",
            type(error).__name__,
        )

        return error_response(
            "Terjadi kesalahan pada server saat mengambil profil",
            500
        )


# =========================================================
# 2. PUT PROFILE
# Memperbarui nama pengguna yang sedang login
# =========================================================

@profile_bp.route("/api/profile/me", methods=["PUT"])
def update_my_profile():

    try:
        # Memvalidasi pengguna
        user = get_authenticated_user()

        if not user:
            return error_response(
                "Token tidak valid atau belum login",
                401
            )

        # Memeriksa format JSON
        data = request.get_json(silent=True)

        if not isinstance(data, dict):
            return error_response(
                "Request body harus menggunakan format JSON",
                400
            )

        # Mengambil nama baru
        nama = data.get("nama")

        if not isinstance(nama, str) or not nama.strip():
            return error_response(
                "Nama harus diisi dan tidak boleh kosong",
                400
            )

        nama = nama.strip()

        # Memastikan profil tersedia
        existing_profile = get_profile_by_user_id(user.id)

        if not existing_profile:
            return error_response(
                "Profil pengguna tidak ditemukan",
                404
            )

        # Menyiapkan data yang akan diperbarui
        update_data = {
            "nama": nama,
            "updated_at": datetime.now(timezone.utc).isoformat()
        }

        # Memperbarui data di Supabase
        response = (
            request.supabase_client.table("profiles")
            .update(update_data)
            .eq("id", user.id)
            .execute()
        )

        if not response.data:
            return error_response(
                "Profil gagal diperbarui",
                500
            )

        return success_response(
            "Profil berhasil diperbarui",
            response.data[0],
            200
        )

    except Exception as error:
        logger.error(
            "Terjadi kesalahan saat memperbarui profil (%s)",
            type(error).__name__,
        )

        return error_response(
            "Terjadi kesalahan pada server saat memperbarui profil",
            500
        )
