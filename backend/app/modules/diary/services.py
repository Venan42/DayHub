from datetime import date

from beanie import PydanticObjectId

from app.modules.diary.content import detect_image_type, referenced_image_ids
from app.modules.diary.exceptions import (
    InvalidImageError,
    ObjectNotFoundError,
)
from app.modules.diary.models import DiaryEntry
from app.modules.diary.repositories import DiaryEntryRepository, DiaryImageRepository


class DiaryService:
    @staticmethod
    async def _check_cover(
        cover_image_id: PydanticObjectId | None, user_id: PydanticObjectId
    ) -> None:
        if cover_image_id is not None and not await DiaryImageRepository.has_image(
            cover_image_id, user_id
        ):
            raise ObjectNotFoundError("Cover image not found")

    @staticmethod
    async def create_entry(
        user_id: PydanticObjectId,
        date: date,
        content: str,
        emoji: str | None,
        cover_image_id: PydanticObjectId | None,
    ) -> DiaryEntry:
        await DiaryService._check_cover(cover_image_id, user_id)
        return await DiaryEntryRepository.create_entry(
            user_id, date, content, emoji, cover_image_id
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
        await DiaryService._check_cover(cover_image_id, user_id)
        return await DiaryEntryRepository.update_entry(
            entry_id, user_id, date, content, emoji, cover_image_id
        )

    @staticmethod
    async def remove_entry(
        entry_id: PydanticObjectId, user_id: PydanticObjectId
    ) -> None:
        """Remove a entrada e as imagens que nenhuma outra entrada usa."""
        entry = await DiaryEntryRepository.get_entry(entry_id, user_id)
        await DiaryEntryRepository.remove_entry(entry_id, user_id)
        image_ids = {
            PydanticObjectId(image_id)
            for image_id in referenced_image_ids(entry.content)
        }
        if entry.cover_image_id is not None:
            image_ids.add(entry.cover_image_id)
        for image_id in image_ids:
            if not await DiaryEntryRepository.is_image_used(user_id, image_id):
                await DiaryImageRepository.remove_image(image_id, user_id)

    @staticmethod
    async def add_image(
        user_id: PydanticObjectId, filename: str, data: bytes
    ) -> PydanticObjectId:
        content_type = detect_image_type(data)
        if content_type is None:
            raise InvalidImageError("File must be a JPEG, PNG, GIF or WebP image")
        return await DiaryImageRepository.create_image(
            user_id, filename, content_type, data
        )
