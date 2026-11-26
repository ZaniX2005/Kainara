
import os
from supabase import create_client

SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_SECRET_KEY = os.getenv("SUPABASE_SECRET_KEY")

if not SUPABASE_URL or not SUPABASE_SECRET_KEY:
    raise ValueError("SUPABASE_URL atau SUPABASE_SECRET_KEY belum diatur")

supabase = create_client(SUPABASE_URL, SUPABASE_SECRET_KEY)

USER_ID = "fb065b7d-4335-4901-9c42-454ebdb63688"

password_baru = input("Masukkan password baru: ")

response = supabase.auth.admin.update_user_by_id(
    USER_ID,
    {"password": password_baru}
)

print("Password berhasil diperbarui!")
print("Email:", response.user.email)
