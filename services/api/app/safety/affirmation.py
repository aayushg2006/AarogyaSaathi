"""Short spoken yes/no answers to a pending proposal ("haan", "nahi", "हो").

Only very short utterances count, so "haan, aur CBC kahan hoga?" is treated as a
new question, not a confirmation.
"""

import re

_YES = {
    "haan",
    "han",
    "haa",
    "ha",
    "haanji",
    "haan ji",
    "ji haan",
    "ji",
    "yes",
    "yeah",
    "yep",
    "ok",
    "okay",
    "theek hai",
    "thik hai",
    "sahi hai",
    "kar do",
    "karo",
    "kar dijiye",
    "save karo",
    "save kar do",
    "हाँ",
    "हां",
    "हा",
    "जी",
    "जी हाँ",
    "हाँ जी",
    "ठीक है",
    "सही है",
    "कर दो",
    "हो",
    "होय",
    "बरोबर",
    "चालेल",
    "ठीक आहे",
}
_NO = {
    "nahi",
    "nahin",
    "na",
    "no",
    "nope",
    "mat karo",
    "rehne do",
    "cancel",
    "नहीं",
    "ना",
    "मत करो",
    "रहने दो",
    "नाही",
    "नको",
}


def _norm(text: str) -> str:
    t = re.sub(r"[^\w\sऀ-ॿ]", " ", (text or "").lower())
    return re.sub(r"\s+", " ", t).strip()


def classify_reply(text: str) -> str | None:
    """'yes', 'no' or None (not a bare yes/no)."""
    t = _norm(text)
    if not t or len(t.split()) > 4:
        return None
    if t in _YES or t.removesuffix(" please") in _YES:
        return "yes"
    if t in _NO:
        return "no"
    return None
