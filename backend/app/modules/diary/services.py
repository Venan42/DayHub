import asyncio
from datetime import date
from typing import BinaryIO

from beanie import PydanticObjectId
from pydantic import ValidationError

from app.modules.diary.content import detect_image_type, image_url, referenced_image_ids
from app.modules.diary.exceptions import (
    ConflictError,
    InvalidImageError,
    ObjectNotFoundError,
)
from app.modules.diary.importer import (
    ImportedNote,
    ImportFileError,
    parse_archive,
    render_content,
)
from app.modules.diary.models import DiaryEntry
from app.modules.diary.repositories import DiaryEntryRepository, DiaryImageRepository
from app.modules.diary.schemas import DiaryImportItemResponse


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

    @staticmethod
    async def import_archive(
        user_id: PydanticObjectId, file: BinaryIO, filename: str, default_year: int
    ) -> list[DiaryImportItemResponse]:
        try:
            notes = await asyncio.to_thread(parse_archive, file, filename, default_year)
        except ImportFileError as exc:
            return [
                DiaryImportItemResponse(
                    source=filename, status="failed", detail=str(exc)
                )
            ]
        return [await DiaryService._import_note(user_id, note) for note in notes]

    @staticmethod
    async def _import_note(
        user_id: PydanticObjectId, note: ImportedNote
    ) -> DiaryImportItemResponse:
        result = DiaryImportItemResponse(
            source=note.source, status="failed", date=note.date, warnings=note.warnings
        )
        if note.date is None:
            result.detail = "Não foi possível identificar a data (DD/MM)"
            return result
        if await DiaryEntryRepository.has_entry(user_id, note.date):
            result.status = "skipped"
            result.detail = "Já existe uma entrada nesta data"
            return result

        image_ids: dict[str, PydanticObjectId] = {}
        try:
            for image in note.images:
                image_ids[image.path] = await DiaryImageRepository.create_image(
                    user_id, image.filename, image.content_type, image.data
                )
            entry = await DiaryEntryRepository.create_entry(
                user_id=user_id,
                date=note.date,
                content=render_content(
                    note, {path: image_url(id_) for path, id_ in image_ids.items()}
                ),
                cover_image_id=next(iter(image_ids.values()), None),
            )
        except Exception as exc:
            # Sem a entrada, as imagens já gravadas ficariam órfãs.
            for image_id in image_ids.values():
                await DiaryImageRepository.remove_image(image_id, user_id)
            if isinstance(exc, ConflictError):
                result.status = "skipped"
                result.detail = "Já existe uma entrada nesta data"
                return result
            if isinstance(exc, ValidationError):
                result.detail = "O texto é grande demais"
                return result
            raise

        result.status = "imported"
        result.entry_id = str(entry.id)
        return result
