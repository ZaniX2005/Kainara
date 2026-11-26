
from flask import Flask, jsonify
from flask_cors import CORS

from app.routes.profile_routes import profile_bp
from app.routes.motif_routes import motif_bp

app = Flask(__name__)
CORS(app)

# Mendaftarkan route motif
app.register_blueprint(motif_bp)

# Mendaftarkan route profile
app.register_blueprint(profile_bp)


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


if __name__ == "__main__":
    app.run(
        debug=True,
        host="0.0.0.0",
        port=5000
    )
