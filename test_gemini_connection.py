
from dotenv import load_dotenv
from google import genai
import os

load_dotenv()

client = genai.Client(
    api_key=os.environ["GEMINI_API_KEY"]
)

models = [
    "gemini-3.8-flash",
    "gemini-3.7-flash",
    "gemini-3.6-flash",
    "gemini-3.5-flash",
    "gemini-3.1-flash-lite",
    "gemini-2.5-flash-lite",
    "gemini-2.5-flash"
]

print("=" * 50)
print("KAINARA AI - GEMINI CONNECTION TEST")
print("=" * 50)

for model in models:
    print(f"\nMenguji model: {model}")

    try:
        response = client.models.generate_content(
            model=model,
            contents=(
                "Perkenalkan dirimu secara singkat "
                "sebagai KaiNara AI, asisten khusus "
                "kain Tapis Lampung."
            )
        )

        print("STATUS: BERHASIL")
        print("MODEL AKTIF:", model)
        print("RESPONS:", response.text)
        break

    except Exception as e:
        status = getattr(e, "code", "Unknown")
        print("STATUS: GAGAL")
        print("Error:", type(e).__name__)
        print("Status code:", status)

        if status != 404:
            print("Pengujian dihentikan.")
            break

else:
    print("\nTidak ada model yang berhasil.")
