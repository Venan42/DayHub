"""Funções puras sobre o markdown das entradas e os bytes das imagens."""

import re
import unicodedata
from datetime import date

IMAGE_PATH = "/diary/images"
EXCERPT_LENGTH = 160

_IMAGE_REFERENCE = re.compile(rf"{IMAGE_PATH}/([0-9a-f]{{24}})")
_MARKDOWN_IMAGE = re.compile(r"!\[[^\]]*\]\([^)]*\)")
_MARKDOWN_LINK = re.compile(r"\[([^\]]*)\]\([^)]*\)")
_MARKDOWN_MARKS = re.compile(r"^\s*(?:#{1,6}|>|[-*+])\s+|[*_`~]+", re.MULTILINE)


def image_url(image_id: object) -> str:
    return f"{IMAGE_PATH}/{image_id}"


def referenced_image_ids(content: str) -> set[str]:
    return set(_IMAGE_REFERENCE.findall(content))


def normalize(text: str) -> str:
    decomposed = unicodedata.normalize("NFKD", text)
    return "".join(c for c in decomposed if not unicodedata.combining(c)).lower()


def plain_text(content: str) -> str:
    text = _MARKDOWN_IMAGE.sub(" ", content)
    text = _MARKDOWN_LINK.sub(r"\1", text)
    return " ".join(_MARKDOWN_MARKS.sub("", text).split())


def build_search_text(entry_date: date, content: str) -> str:
    return normalize(f"{entry_date:%d/%m/%Y} {plain_text(content)}")


def excerpt(content: str) -> str:
    text = plain_text(content)
    if len(text) <= EXCERPT_LENGTH:
        return text
    return text[:EXCERPT_LENGTH].rstrip() + "…"


def detect_image_type(data: bytes) -> str | None:
    """Identifica a imagem pela assinatura, sem confiar na extensão."""
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if data.startswith((b"GIF87a", b"GIF89a")):
        return "image/gif"
    if data.startswith(b"RIFF") and data[8:12] == b"WEBP":
        return "image/webp"
    return None
