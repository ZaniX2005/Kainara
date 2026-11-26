
import os
from supabase import create_client
from dotenv import load_dotenv

# Membaca konfigurasi .env
load_dotenv()

SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_KEY = os.getenv("SUPABASE_KEY")

# Membuat koneksi ke Supabase
if not SUPABASE_URL or not SUPABASE_KEY:
    raise ValueError("Konfigurasi Supabase belum lengkap!")

supabase = create_client(
    SUPABASE_URL,
    SUPABASE_KEY
)
