import re
from datetime import UTC, date, datetime

from beanie import PydanticObjectId
from beanie.operators import Or, RegEx
from pymongo.errors import DuplicateKeyError

from app.modules.diary.content import build_search_text, image_url, normalize
from app.modules.diary.exceptions import ConflictError, ObjectNotFoundError
from app.modules.diary.models import DiaryEntry


class DiaryEntryRepository:
    @staticmethod
    async def create_entry(
        user_id: PydanticObjectId,
        date: date,
        content: str,
        emoji: str | None = None,
        cover_image_id: PydanticObjectId | None = None,
    ) -> DiaryEntry:
        entry = DiaryEntry(
            user_id=user_id,
            date=date,
            content=content,
            emoji=emoji,
            cover_image_id=cover_image_id,
            search_text=build_search_text(date, content),
        )
        try:
            await entry.insert()
        except DuplicateKeyError as exc:
            raise ConflictError("Diary entry already exists for this date") from exc
        return entry

    @staticmethod
    async def get_entry(
        entry_id: PydanticObjectId, user_id: PydanticObjectId
    ) -> DiaryEntry:
        entry = await DiaryEntry.find_one(
            DiaryEntry.id == entry_id, DiaryEntry.user_id == user_id
        )
        if entry is None:
            raise ObjectNotFoundError("Diary entry not found")
        return entry

    @staticmethod
    async def has_entry(user_id: PydanticObjectId, date: date) -> bool:
        return await DiaryEntry.find(
            DiaryEntry.user_id == user_id, DiaryEntry.date == date
        ).exists()

    @staticmethod
    async def search_entry(
        user_id: PydanticObjectId,
        date_from: date | None = None,
        date_to: date | None = None,
        query: str | None = None,
        limit: int = 50,
        offset: int = 0,
    ) -> list[DiaryEntry]:
        filters = [DiaryEntry.user_id == user_id]
        if date_from is not None:
            filters.append(DiaryEntry.date >= date_from)
        if date_to is not None:
            filters.append(DiaryEntry.date <= date_to)
        # Cada palavra precisa aparecer, em qualquer ordem.
        for term in normalize(query or "").split():
            filters.append(RegEx(DiaryEntry.search_text, re.escape(term)))
        return (
            await DiaryEntry.find(*filters)
            .sort("-date")
            .skip(offset)
            .limit(limit)
            .to_list()
        )

    @staticmethod
    async def update_entry(
        entry_id: PydanticObjectId,
        user_id: PydanticObjectId,
        date: date,
        content: str,
        emoji: str | None,
        cover_image_id: PydanticObjectId | None,
    ) -> DiaryEntry:
        entry = await DiaryEntryRepository.get_entry(entry_id, user_id)
        try:
            await entry.set(
                {
                    "date": date,
                    "content": content,
                    "emoji": emoji,
                    "cover_image_id": cover_image_id,
                    "search_text": build_search_text(date, content),
                    "updated_at": datetime.now(UTC),
                }
            )
        except DuplicateKeyError as exc:
            raise ConflictError("Diary entry already exists for this date") from exc
        return entry

    @staticmethod
    async def remove_entry(
        entry_id: PydanticObjectId, user_id: PydanticObjectId
    ) -> None:
        entry = await DiaryEntryRepository.get_entry(entry_id, user_id)
        await entry.delete()

    @staticmethod
    async def is_image_used(
        user_id: PydanticObjectId, image_id: PydanticObjectId
    ) -> bool:
        return await DiaryEntry.find(
            DiaryEntry.user_id == user_id,
            Or(
                DiaryEntry.cover_image_id == image_id,
                RegEx(DiaryEntry.content, re.escape(image_url(image_id))),
            ),
        ).exists()
