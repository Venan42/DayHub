from datetime import UTC, datetime
from datetime import date as Date
from typing import ClassVar

from beanie import Document, PydanticObjectId
from pydantic import Field
from pymongo import ASCENDING, IndexModel

MAX_CONTENT_LENGTH = 500_000


class DiaryEntry(Document):
    user_id: PydanticObjectId
    date: Date
    emoji: str | None = Field(default=None, min_length=1, max_length=32)
    cover_image_id: PydanticObjectId | None = None
    content: str = Field(default="", max_length=MAX_CONTENT_LENGTH)
    # Conteúdo sem acentos e em minúsculas, usado somente pela busca.
    search_text: str = ""
    created_at: datetime = Field(default_factory=lambda: datetime.now(UTC))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(UTC))

    class Settings:
        name = "diary_entries"
        indexes: ClassVar[list[IndexModel]] = [
            IndexModel([("user_id", ASCENDING), ("date", ASCENDING)], unique=True)
        ]
