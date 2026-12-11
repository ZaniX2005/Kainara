
from dotenv import load_dotenv
from google import genai
from google.genai import types
from pathlib import Path
import os
import time
import mimetypes

load_dotenv()

client = genai.Client(
    api_key=os.environ["GEMINI_API_KEY"]
)

models = [
    "gemini-3.8-flash",
    "gemini-3.5-flash",
    "gemini-3.1-flash-lite"
]

image_path = Path(__file__).resolve().parent / "test_tapis.png"

if not image_path.is_file():
    raise FileNotFoundError(
        f"Gambar tidak ditemukan: {image_path}"
    )

mime_type = mimetypes.guess_type(image_path)[0]

image_part = types.Part.from_bytes(
    data=image_path.read_bytes(),
    mime_type=mime_type
)

prompt = """
Kamu adalah KaiNara AI, asisten khusus
kain Tapis Lampung.

Analisis gambar yang diberikan:

1. Apakah gambar merupakan kain Tapis?
2. Apa kemungkinan nama motifnya?
3. Apa karakteristik visual motifnya?
4. Apa warna dominannya?
5. Berikan perkiraan kode HEX warna.
6. Berikan rekomendasi mix and match outfit.
7. Jelaskan alasan rekomendasi tersebut.

Jangan mengarang nama motif.
Jangan membuat confidence score palsu.
Jika tidak yakin, nyatakan ketidakpastian.
Jika bukan kain Tapis, tolak identifikasi.

Gunakan bahasa Indonesia.
"""

success = False
stop = False

print("=" * 50)
print("KAINARA AI VISION TEST")
print("=" * 50)
print("File:", image_path.name)
print("Format:", mime_type)
print("Ukuran:", image_path.stat().st_size, "bytes")

for model in models:

    print(f"\nMenguji model: {model}")

    for attempt in range(3):

        try:
            response = client.models.generate_content(
                model=model,
                contents=[image_part, prompt]
            )

            if not response.text:
                print("Respons teks kosong.")
                break

            print("\nSTATUS: BERHASIL")
            print("MODEL AKTIF:", model)
            print("\nHASIL ANALISIS:")
            print(response.text)

            success = True
            break

        except Exception as e:

            status = getattr(e, "code", None)

            print("Percobaan:", attempt + 1)
            print("Error:", type(e).__name__)
            print("Status code:", status)

            if status in [500, 502, 503, 504]:

                if attempt < 2:
                    delay = 5 * (2 ** attempt)
                    print(f"Retry dalam {delay} detik...")
                    time.sleep(delay)
                else:
                    print("Beralih ke model berikutnya.")

            elif status == 404:
                print("Model tidak tersedia.")
                break

            else:
                print("Pengujian dihentikan.")
                stop = True
                break

    if success or stop:
        break

if not success:
    print("\nSTATUS AKHIR: GAGAL")
    print("Belum ada model yang berhasil.")
