"""Leitura dos zips exportados em markdown pelo app de notas do celular.

Cada zip traz um `.md` e as imagens numeradas (`img_001`, `img_002`, ...). Este
módulo só interpreta os arquivos; quem grava no banco é o `DiaryService`.
"""

import re
import zlib
from collections.abc import Callable
from dataclasses import dataclass, field
from datetime import date
from pathlib import PurePosixPath
from typing import BinaryIO
from urllib.parse import unquote
from zipfile import BadZipFile, ZipFile

from app.modules.diary.content import detect_image_type

MAX_UNCOMPRESSED_SIZE = 300 * 1024 * 1024

_DATE = re.compile(r"(\d{1,2})[/\-_.](\d{1,2})(?:[/\-_.](\d{4}|\d{2}))?(?!\d)")
_REFERENCE = re.compile(
    r"!?\[(?P<alt>[^\]]*)\]\(\s*<?(?P<link>[^)>\"]+?)>?(?:\s+\"[^\"]*\")?\s*\)"
    r"|<img\b[^>]*?\bsrc=[\"'](?P<src>[^\"']+)[\"'][^>]*>",
    re.IGNORECASE,
)


class ImportFileError(Exception):
    pass


@dataclass(frozen=True)
class ImportedImage:
    path: str
    content_type: str
    data: bytes

    @property
    def filename(self) -> str:
        return PurePosixPath(self.path).name


@dataclass
class ImportedNote:
    source: str
    content: str
    date: date | None
    images: list[ImportedImage] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)


def _parse_date(text: str, default_year: int) -> tuple[date, str] | None:
    """Lê a data no início do texto e devolve também o que sobrou dele."""
    match = _DATE.match(text)
    if match is None:
        return None
    day, month, year = match.groups()
    full_year = default_year if year is None else int(year)
    if full_year < 100:
        full_year += 2000
    try:
        return date(full_year, int(month), int(day)), text[match.end() :]
    except ValueError:
        return None


def resolve_date(
    content: str, note_path: str, archive_name: str, default_year: int
) -> tuple[date | None, str]:
    """Descobre o dia da nota e remove a linha de título que só repete a data."""
    lines = content.splitlines()
    index = next((i for i, line in enumerate(lines) if line.strip()), None)
    title = None
    if index is not None:
        clean_line = lines[index].replace("\\", "").strip("#*_ \t")
        title = _parse_date(clean_line, default_year)
        if title is not None and not title[1].strip():
            return title[0], "\n".join(lines[index + 1 :]).strip()

    for candidate in (
        _parse_date(PurePosixPath(note_path).stem, default_year),
        title,
        _parse_date(PurePosixPath(archive_name).stem, default_year),
    ):
        if candidate is not None:
            return candidate[0], content.strip()
    return None, content.strip()


def _find_image(
    reference: str, note_path: str, images: list[ImportedImage]
) -> ImportedImage | None:
    target = PurePosixPath(unquote(reference.strip()).replace("\\", "/"))
    full_path = str(PurePosixPath(note_path).parent / target)
    matchers: tuple[Callable[[PurePosixPath], bool], ...] = (
        lambda path: str(path) == full_path,
        lambda path: path.name == target.name,
        lambda path: path.stem == target.stem,
    )
    for matches in matchers:
        for image in images:
            if matches(PurePosixPath(image.path)):
                return image
    return None


def _link_images(
    content: str, note_path: str, images: list[ImportedImage]
) -> tuple[str, list[ImportedImage], list[str]]:
    """Troca cada referência por `![alt](<caminho da imagem no zip>)`."""
    used: list[ImportedImage] = []
    missing: list[str] = []

    def replace(match: re.Match[str]) -> str:
        reference = match["link"] or match["src"]
        if re.match(r"[a-z][a-z0-9+.-]*:", reference, re.IGNORECASE):
            return match[0]
        image = _find_image(reference, note_path, images)
        if image is None:
            if match[0].startswith(("!", "<")):
                missing.append(reference)
            return match[0]
        if image not in used:
            used.append(image)
        return f"![{match['alt'] or ''}]({_placeholder(image)})"

    return _REFERENCE.sub(replace, content), used, missing


def _placeholder(image: ImportedImage) -> str:
    return f"zip-image:{image.path}:"


def render_content(note: ImportedNote, urls: dict[str, str]) -> str:
    """Aplica as URLs definitivas das imagens, indexadas pelo caminho no zip."""
    content = note.content
    for image in note.images:
        content = content.replace(f"({_placeholder(image)})", f"({urls[image.path]})")
    return content


def _read_members(
    file: BinaryIO,
) -> tuple[list[tuple[str, str]], list[ImportedImage], list[str]]:
    notes: list[tuple[str, str]] = []
    images: list[ImportedImage] = []
    warnings: list[str] = []
    try:
        with ZipFile(file) as archive:
            members = [
                info
                for info in archive.infolist()
                if not info.is_dir() and not info.filename.startswith("__MACOSX/")
            ]
            if sum(info.file_size for info in members) > MAX_UNCOMPRESSED_SIZE:
                raise ImportFileError("O conteúdo do zip é grande demais")
            for info in sorted(members, key=lambda info: info.filename):
                data = archive.read(info)
                content_type = detect_image_type(data)
                if content_type is not None:
                    images.append(ImportedImage(info.filename, content_type, data))
                elif info.filename.lower().endswith((".md", ".markdown")):
                    notes.append((info.filename, data.decode("utf-8-sig")))
                else:
                    warnings.append(f"Arquivo ignorado: {info.filename}")
    except UnicodeDecodeError as exc:
        raise ImportFileError("O markdown não está em UTF-8") from exc
    except (
        BadZipFile,
        EOFError,
        NotImplementedError,
        OSError,
        RuntimeError,
        zlib.error,
    ) as exc:
        raise ImportFileError("O arquivo não é um zip válido") from exc
    return notes, images, warnings


def parse_archive(
    file: BinaryIO, archive_name: str, default_year: int
) -> list[ImportedNote]:
    members, images, ignored = _read_members(file)
    if not members:
        raise ImportFileError("Nenhum arquivo .md encontrado no zip")

    notes: list[ImportedNote] = []
    for path, raw_content in members:
        entry_date, body = resolve_date(raw_content, path, archive_name, default_year)
        content, used, missing = _link_images(body, path, images)
        notes.append(
            ImportedNote(
                source=archive_name if len(members) == 1 else f"{archive_name}/{path}",
                content=content,
                date=entry_date,
                images=used,
                warnings=[f"Imagem não encontrada no zip: {name}" for name in missing],
            )
        )

    used_paths = {image.path for note in notes for image in note.images}
    unused = [image for image in images if image.path not in used_paths]
    first = notes[0]
    first.warnings.extend(ignored)
    if len(notes) == 1 and unused:
        # Sem referência no texto não há como saber a posição: vão para o final.
        first.content = "\n\n".join(
            [first.content, *(f"![]({_placeholder(image)})" for image in unused)]
        ).strip()
        first.images.extend(unused)
        first.warnings.append(
            f"{len(unused)} imagem(ns) sem posição no texto, adicionada(s) ao final"
        )
    else:
        first.warnings.extend(
            f"Imagem sem nota correspondente: {image.path}" for image in unused
        )
    return notes
