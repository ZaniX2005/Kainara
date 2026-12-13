
import logging
import os

from flask import Flask, jsonify, request
from flask_cors import CORS
from werkzeug.exceptions import RequestEntityTooLarge

from app.routes.profile_routes import profile_bp
from app.routes.motif_routes import motif_bp
from app.routes.ai_routes import ai_bp
from app.config.supabase_client import supabase

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 6 * 1024 * 1024
logger = logging.getLogger(__name__)


def configure_cors(flask_app, origins):
    """Enable browser CORS only for explicitly trusted origins.

    Native Flutter clients do not use browser CORS. Keep the default empty so
    deployments must opt in to each browser origin they actually serve.
    """
    normalized_origins = [
        origin.strip().rstrip("/")
        for origin in origins
        if origin.strip()
    ]
    if "*" in normalized_origins:
        raise ValueError("CORS_ALLOWED_ORIGINS must list explicit origins, not '*'")
    CORS(
        flask_app,
        resources={r"/api/*": {"origins": normalized_origins}},
    )


configure_cors(
    app,
    os.getenv("CORS_ALLOWED_ORIGINS", "").split(","),
)

# Mendaftarkan route motif
app.register_blueprint(motif_bp)

# Mendaftarkan route profile
app.register_blueprint(profile_bp)
app.register_blueprint(ai_bp)


@app.after_request
def protect_private_responses(response):
    response.headers["X-Content-Type-Options"] = "nosniff"
    if request.blueprint in {"profile", "ai"} or "Authorization" in request.headers:
        response.headers["Cache-Control"] = "private, no-store"
    return response


@app.errorhandler(RequestEntityTooLarge)
def request_too_large(_error):
    return jsonify({
        "status": "error",
        "code": "request_too_large",
        "message": "Ukuran request melebihi batas server.",
    }), 413


@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "status": "success",
        "message": "Backend KAINARA berhasil dijalankan!"
    })


@app.route("/api/health", methods=["GET"])
def health():
    return jsonify({
        "status": "healthy",
        "application": "KAINARA Backend",
        "version": "1.0.0"
    })


@app.route("/api/ready", methods=["GET"])
def readiness():
    """Confirm the Supabase read path is available for production traffic."""
    try:
        supabase.table("motifs").select("id").limit(1).execute()
        return jsonify({"status": "ready", "application": "KAINARA Backend"}), 200
    except Exception as error:
        logger.warning("Readiness check failed (%s)", type(error).__name__)
        return jsonify({"status": "not_ready"}), 503


if __name__ == "__main__":
    app.run(
        debug=os.getenv("FLASK_DEBUG", "false").lower() == "true",
        host=os.getenv("FLASK_HOST", "127.0.0.1"),
        port=int(os.getenv("PORT", "5000"))
    )
