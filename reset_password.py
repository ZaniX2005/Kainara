"""Explicitly confirmed, one-off Supabase admin password reset utility.

This script is not part of the Flask request path. It requires a target user ID
and a second confirmation before it can use the service-role credential.
"""

import argparse
import getpass
import os
import re
import sys
from uuid import UUID

from dotenv import load_dotenv
from supabase import create_client


def _parse_args(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--user-id",
        required=True,
        help="Supabase Auth user UUID whose password will be changed",
    )
    return parser.parse_args(argv)


def _valid_password(password):
    return len(password) >= 6 and re.search(r"[0-9]", password) is not None


def main(argv=None):
    args = _parse_args(argv)
    try:
        user_id = str(UUID(args.user_id))
    except ValueError:
        print("User ID harus berupa UUID yang valid.", file=sys.stderr)
        return 2

    load_dotenv()
    supabase_url = os.getenv("SUPABASE_URL")
    service_role_key = os.getenv("SUPABASE_SERVICE_ROLE_KEY")
    if not supabase_url or not service_role_key:
        print(
            "SUPABASE_URL dan SUPABASE_SERVICE_ROLE_KEY harus dikonfigurasi lokal.",
            file=sys.stderr,
        )
        return 2

    confirmation = f"RESET {user_id}"
    if input(f"Ketik '{confirmation}' untuk mengonfirmasi perubahan: ") != confirmation:
        print("Perubahan dibatalkan.")
        return 1

    password = getpass.getpass("Password baru: ")
    password_confirmation = getpass.getpass("Ulangi password baru: ")
    if password != password_confirmation:
        print("Konfirmasi password tidak cocok.", file=sys.stderr)
        return 2
    if not _valid_password(password):
        print(
            "Password minimal 6 karakter dan harus mengandung satu angka.",
            file=sys.stderr,
        )
        return 2

    try:
        client = create_client(supabase_url, service_role_key)
        client.auth.admin.update_user_by_id(user_id, {"password": password})
    except Exception as error:
        # Do not print provider error messages; they may include request details.
        print(
            f"Reset password gagal ({type(error).__name__}).",
            file=sys.stderr,
        )
        return 1

    print("Password berhasil diperbarui.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
