from datetime import date as Date
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field

from app.modules.diary.models import MAX_CONTENT_LENGTH


class SaveDiaryEntry(BaseModel):
    date: Date
    emoji: str | None = Field(default=None, min_length=1, max_length=32)
    cover_image_id: str | None = None
    content: str = Field(default="", max_length=MAX_CONTENT_LENGTH)


class DiaryEntrySummaryResponse(BaseModel):
    id: str
    date: Date
    emoji: str | None
    cover_image_id: str | None
    excerpt: str


class DiaryEntryResponse(BaseModel):
    id: str
    date: Date
    emoji: str | None
    cover_image_id: str | None
    content: str
    created_at: datetime
    updated_at: datetime


class DiaryImageResponse(BaseModel):
    id: str
    url: str


class DiaryImportItemResponse(BaseModel):
    source: str
    status: Literal["imported", "skipped", "failed"]
    date: Date | None = None
    entry_id: str | None = None
    detail: str | None = None
    warnings: list[str] = []


class DiaryImportResponse(BaseModel):
    imported: int
    skipped: int
    failed: int
    items: list[DiaryImportItemResponse]
