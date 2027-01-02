from datetime import date
from typing import Annotated, ClassVar

from beanie import PydanticObjectId
from bson.errors import InvalidId
from litestar import Controller, Request, Response, delete, get, post, put
from litestar.datastructures import UploadFile
from litestar.di import NamedDependency, Provide
from litestar.enums import RequestEncodingType
from litestar.params import Body, FromPath, FromQuery, Parameter, SkipValidation
from litestar.status_codes import HTTP_200_OK, HTTP_201_CREATED, HTTP_204_NO_CONTENT

from app.modules.auth.dependencies import provide_current_user
from app.modules.auth.models import User
from app.modules.diary.content import excerpt, image_url
from app.modules.diary.exceptions import (
    ConflictError,
    InvalidImageError,
    ObjectNotFoundError,
)
from app.modules.diary.models import DiaryEntry
from app.modules.diary.repositories import DiaryEntryRepository, DiaryImageRepository
from app.modules.diary.schemas import (
    DiaryEntryResponse,
    DiaryEntrySummaryResponse,
    DiaryImageResponse,
    DiaryImportResponse,
    SaveDiaryEntry,
)
from app.modules.diary.services import DiaryService

MAX_IMAGE_REQUEST_SIZE = 20 * 1024 * 1024
MAX_IMPORT_REQUEST_SIZE = 200 * 1024 * 1024


def _error_handler(status_code: int):
    def handler(_: Request, exc: Exception) -> Response:
        return Response(
            {"status_code": status_code, "detail": str(exc)}, status_code=status_code
        )

    return handler


def _object_id(value: str) -> PydanticObjectId:
    try:
        return PydanticObjectId(value)
    except InvalidId as exc:
        raise ObjectNotFoundError("Object not found") from exc


def _user_id(user: User) -> PydanticObjectId:
    if user.id is None:
        raise ValueError("Current user must have an ID")
    return PydanticObjectId(user.id)


def _optional_id(value: PydanticObjectId | None) -> str | None:
    return str(value) if value is not None else None


def _entry_response(entry: DiaryEntry) -> DiaryEntryResponse:
    return DiaryEntryResponse(
        id=str(entry.id),
        date=entry.date,
        emoji=entry.emoji,
        cover_image_id=_optional_id(entry.cover_image_id),
        content=entry.content,
        created_at=entry.created_at,
        updated_at=entry.updated_at,
    )


def _summary_response(entry: DiaryEntry) -> DiaryEntrySummaryResponse:
    return DiaryEntrySummaryResponse(
        id=str(entry.id),
        date=entry.date,
        emoji=entry.emoji,
        cover_image_id=_optional_id(entry.cover_image_id),
        excerpt=excerpt(entry.content),
    )


class DiaryController(Controller):
    path = "/diary"
    dependencies: ClassVar[dict[str, Provide]] = {
        "current_user": Provide(provide_current_user)
    }
    exception_handlers: ClassVar = {
        ObjectNotFoundError: _error_handler(404),
        ConflictError: _error_handler(409),
        InvalidImageError: _error_handler(400),
    }

    @get(path="/entries", status_code=HTTP_200_OK)
    async def search_entries(
        self,
        current_user: SkipValidation[NamedDependency[User]],
        from_date: FromQuery[date | None] = None,
        to_date: FromQuery[date | None] = None,
        search: FromQuery[str | None] = None,
        limit: Annotated[int, Parameter(ge=1, le=100)] = 50,
        offset: Annotated[int, Parameter(ge=0)] = 0,
    ) -> list[DiaryEntrySummaryResponse]:
        entries = await DiaryEntryRepository.search_entry(
            user_id=_user_id(current_user),
            date_from=from_date,
            date_to=to_date,
            query=search,
            limit=limit,
            offset=offset,
        )
        return [_summary_response(entry) for entry in entries]

    @post(path="/entries", status_code=HTTP_201_CREATED)
    async def create_entry(
        self,
        data: SaveDiaryEntry,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> DiaryEntryResponse:
        entry = await DiaryService.create_entry(
            user_id=_user_id(current_user),
            date=data.date,
            content=data.content,
            emoji=data.emoji,
            cover_image_id=(
                _object_id(data.cover_image_id) if data.cover_image_id else None
            ),
        )
        return _entry_response(entry)

    @get(path="/entries/{entry_id:str}", status_code=HTTP_200_OK)
    async def get_entry(
        self,
        entry_id: FromPath[str],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> DiaryEntryResponse:
        entry = await DiaryEntryRepository.get_entry(
            _object_id(entry_id), _user_id(current_user)
        )
        return _entry_response(entry)

    @put(path="/entries/{entry_id:str}", status_code=HTTP_200_OK)
    async def update_entry(
        self,
        entry_id: FromPath[str],
        data: SaveDiaryEntry,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> DiaryEntryResponse:
        entry = await DiaryService.update_entry(
            entry_id=_object_id(entry_id),
            user_id=_user_id(current_user),
            date=data.date,
            content=data.content,
            emoji=data.emoji,
            cover_image_id=(
                _object_id(data.cover_image_id) if data.cover_image_id else None
            ),
        )
        return _entry_response(entry)

    @delete(path="/entries/{entry_id:str}", status_code=HTTP_204_NO_CONTENT)
    async def delete_entry(
        self,
        entry_id: FromPath[str],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> None:
        await DiaryService.remove_entry(_object_id(entry_id), _user_id(current_user))

    @post(
        path="/images",
        status_code=HTTP_201_CREATED,
        request_max_body_size=MAX_IMAGE_REQUEST_SIZE,
    )
    async def upload_image(
        self,
        data: Annotated[UploadFile, Body(media_type=RequestEncodingType.MULTI_PART)],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> DiaryImageResponse:
        image_id = await DiaryService.add_image(
            _user_id(current_user), data.filename, await data.read()
        )
        return DiaryImageResponse(id=str(image_id), url=image_url(image_id))

    @get(path="/images/{image_id:str}", status_code=HTTP_200_OK)
    async def get_image(
        self,
        image_id: FromPath[str],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> Response[bytes]:
        image = await DiaryImageRepository.get_image(
            _object_id(image_id), _user_id(current_user)
        )
        return Response(
            image.data,
            media_type=image.content_type,
            headers={
                "Cache-Control": "private, max-age=31536000, immutable",
                "X-Content-Type-Options": "nosniff",
            },
        )

    @post(
        path="/import",
        status_code=HTTP_200_OK,
        request_max_body_size=MAX_IMPORT_REQUEST_SIZE,
    )
    async def import_entries(
        self,
        data: Annotated[
            list[UploadFile], Body(media_type=RequestEncodingType.MULTI_PART)
        ],
        current_user: SkipValidation[NamedDependency[User]],
        default_year: Annotated[int, Parameter(ge=2000, le=2100)] = 2026,
    ) -> DiaryImportResponse:
        user_id = _user_id(current_user)
        items = [
            item
            for upload in data
            for item in await DiaryService.import_archive(
                user_id, upload.file, upload.filename, default_year
            )
        ]
        return DiaryImportResponse(
            imported=sum(item.status == "imported" for item in items),
            skipped=sum(item.status == "skipped" for item in items),
            failed=sum(item.status == "failed" for item in items),
            items=items,
        )
