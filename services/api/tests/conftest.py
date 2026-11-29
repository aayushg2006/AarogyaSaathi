import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

# Tests never read a real .env.
os.environ.setdefault("APP_ENV", "test")

# Settings would otherwise load services/api/.env (real keys) from the working directory.
from app.config import Settings  # noqa: E402

Settings.model_config["env_file"] = None
for _key in [k for k in os.environ if k.startswith(("SUPABASE_", "SARVAM_", "GEMINI_", "WISPR_", "STT_"))]:
    del os.environ[_key]
