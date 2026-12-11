"""Compatibility exports for the canonical Supabase client module."""

from app.config.supabase_client import create_user_client, supabase

__all__ = ["create_user_client", "supabase"]
