
import base64
import json
import os

from dotenv import load_dotenv
from supabase import create_client

# Membaca konfigurasi dari .env
load_dotenv()

SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_KEY = (
    os.getenv("SUPABASE_PUBLISHABLE_KEY")
    or os.getenv("SUPABASE_ANON_KEY")
    or os.getenv("SUPABASE_KEY")
)


def classify_supabase_key(key):
    """Return a non-secret key class without returning or logging the key."""
    if not key:
        return "missing"
    if key.startswith("sb_publishable_"):
        return "publishable"
    if key.startswith("sb_secret_"):
        return "secret"
    try:
        payload_segment = key.split(".")[1]
        payload = json.loads(
            base64.urlsafe_b64decode(
                payload_segment + "=" * (-len(payload_segment) % 4)
            )
        )
    except (IndexError, ValueError, json.JSONDecodeError):
        return "unrecognized"
    return {
        "anon": "legacy_anon",
        "service_role": "legacy_service_role",
    }.get(payload.get("role"), "unrecognized")

if not SUPABASE_URL or not SUPABASE_KEY:
    raise ValueError(
        "SUPABASE_URL dan SUPABASE_PUBLISHABLE_KEY (atau SUPABASE_ANON_KEY) diperlukan"
    )

if classify_supabase_key(SUPABASE_KEY) not in {"publishable", "legacy_anon"}:
    raise ValueError(
        "Backend hanya menerima Supabase publishable/anon key; secret/service-role key ditolak"
    )

# Membuat koneksi ke Supabase
def create_user_client(access_token=None):
    """Create an isolated Supabase client for a single authenticated request.

    Applying a user's JWT to a process-wide PostgREST client can leak auth state
    between concurrent requests. A per-request client keeps the JWT scoped to
    the request and lets PostgreSQL RLS evaluate the user's permissions.
    """
    client = create_client(SUPABASE_URL, SUPABASE_KEY)
    if access_token:
        client.postgrest.auth(access_token)
    return client


# Shared client is reserved for public, non-user-scoped queries.
supabase = create_client(SUPABASE_URL, SUPABASE_KEY)
