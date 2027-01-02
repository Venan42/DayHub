"""Testes do leitor de zips do celular (não precisam de banco)."""

from datetime import date
from io import BytesIO
from zipfile import ZipFile

import pytest

from app.modules.diary.importer import (
    ImportFileError,
    parse_archive,
    render_content,
    resolve_date,
)

JPEG = b"\xff\xd8\xff\xe0jpeg"
PNG = b"\x89PNG\r\n\x1a\npng"


def make_zip(files: dict[str, bytes | str]) -> BytesIO:
    buffer = BytesIO()
    with ZipFile(buffer, "w") as archive:
        for name, data in files.items():
            archive.writestr(name, data)
    buffer.seek(0)
    return buffer


def parse_one(files: dict[str, bytes | str], name: str = "nota.zip"):
    notes = parse_archive(make_zip(files), name, 2026)
    assert len(notes) == 1
    return notes[0]


def render(note) -> str:
    return render_content(note, {i.path: f"/{i.filename}" for i in note.images})


@pytest.mark.parametrize(
    ("content", "path", "archive", "expected", "body"),
    [
        ("25/12\n\nNatal", "dia.md", "a.zip", date(2026, 12, 25), "Natal"),
        ("# **25/12**\nNatal", "dia.md", "a.zip", date(2026, 12, 25), "Natal"),
        ("\n01/01/2027\n\nx", "dia.md", "a.zip", date(2027, 1, 1), "x"),
        ("5/3/25\nx", "dia.md", "a.zip", date(2025, 3, 5), "x"),
        ("Natal", "25-12.md", "a.zip", date(2026, 12, 25), "Natal"),
        ("Natal", "dia.md", "25_12 (1).zip", date(2026, 12, 25), "Natal"),
        ("25/12 Natal", "dia.md", "a.zip", date(2026, 12, 25), "25/12 Natal"),
        ("10/10 foi a nota", "25-12.md", "a.zip", date(2026, 12, 25), None),
        ("Natal", "dia.md", "2027-01-02.zip", None, "Natal"),
        ("31/02\nx", "dia.md", "a.zip", None, None),
        ("", "dia.md", "a.zip", None, ""),
    ],
)
def test_resolve_date(content, path, archive, expected, body):
    entry_date, text = resolve_date(content, path, archive, 2026)
    assert entry_date == expected
    assert text == (content if body is None else body)


def test_keeps_images_where_they_were_written():
    note = parse_one(
        {
            "dia.md": "25/12\nantes\n![](img_002.png)\nmeio\n"
            '<img src="./img_001.jpg" width="10">\nfim',
            "img_001.jpg": JPEG,
            "img_002.png": PNG,
        }
    )
    assert render(note) == "antes\n![](/img_002.png)\nmeio\n![](/img_001.jpg)\nfim"
    assert note.warnings == []


def test_image_named_as_markdown_is_still_an_image():
    note = parse_one({"dia.md": "25/12\n![a](img_001.md)", "img_001.md": JPEG})
    assert render(note) == "![a](/img_001.md)"


def test_unreferenced_images_go_to_the_end_in_order():
    note = parse_one(
        {"dia.md": "25/12\ntexto", "img_002.jpg": JPEG, "img_001.jpg": PNG}
    )
    assert render(note) == "texto\n\n![](/img_001.jpg)\n\n![](/img_002.jpg)"
    assert len(note.warnings) == 1


def test_missing_and_external_images_are_left_untouched():
    content = "![](img_009.jpg) ![](https://example.com/a.jpg) [b](c.html)"
    note = parse_one({"dia.md": f"25/12\n{content}"})
    assert render(note) == content
    assert note.warnings == ["Imagem não encontrada no zip: img_009.jpg"]


def test_zip_with_many_notes_uses_the_images_of_each_folder():
    notes = parse_archive(
        make_zip(
            {
                "a/24-12.md": "![](img_001.jpg)",
                "a/img_001.jpg": JPEG,
                "b/25-12.md": "![](img_001.jpg)",
                "b/img_001.jpg": PNG,
            }
        ),
        "tudo.zip",
        2026,
    )
    assert [note.date.day for note in notes] == [24, 25]
    assert [note.images[0].data for note in notes] == [JPEG, PNG]


@pytest.mark.parametrize(
    "file", [BytesIO(b"x"), make_zip({"a.jpg": JPEG}), make_zip({"a.md": b"\xe7"})]
)
def test_invalid_archives(file):
    with pytest.raises(ImportFileError):
        parse_archive(file, "a.zip", 2026)
