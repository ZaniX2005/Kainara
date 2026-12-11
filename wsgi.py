"""WSGI entry point for Gunicorn.

The repository has both a top-level `app.py` script and an `app/` Python
package. Importing `app:app` resolves to the package, so deployments should use
`wsgi:app` instead.
"""

import importlib.util
from pathlib import Path


_script_path = Path(__file__).with_name("app.py")
_spec = importlib.util.spec_from_file_location("kainara_flask_application", _script_path)
if _spec is None or _spec.loader is None:
    raise RuntimeError("Unable to load the Flask application entry point")

_module = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_module)
app = _module.app
