from dataclasses import dataclass

from beanie import PydanticObjectId
from gridfs import AsyncGridFSBucket
from gridfs.errors import NoFile

from app.modules.diary.exceptions import ObjectNotFoundError
from app.modules.diary.models import DiaryEntry


@dataclass(frozen=True)
class DiaryImage:
    content_type: str
    data: bytes


class DiaryImageRepository:
    """Guarda as imagens no GridFS, no mesmo MongoDB das entradas."""

    @staticmethod
    def _bucket() -> AsyncGridFSBucket:
        database = DiaryEntry.get_pymongo_collection().database
        return AsyncGridFSBucket(database, bucket_name="diary_images")

    @staticmethod
    async def create_image(
        user_id: PydanticObjectId, filename: str, content_type: str, data: bytes
    ) -> PydanticObjectId:
        image_id = await DiaryImageRepository._bucket().upload_from_stream(
            filename,
            data,
            metadata={"user_id": user_id, "content_type": content_type},
        )
        return PydanticObjectId(image_id)

    @staticmethod
    async def has_image(image_id: PydanticObjectId, user_id: PydanticObjectId) -> bool:
        cursor = DiaryImageRepository._bucket().find(
            {"_id": image_id, "metadata.user_id": user_id}, limit=1
        )
        return bool(await cursor.to_list())

    @staticmethod
    async def get_image(
        image_id: PydanticObjectId, user_id: PydanticObjectId
    ) -> DiaryImage:
        try:
            stream = await DiaryImageRepository._bucket().open_download_stream(image_id)
        except NoFile as exc:
            raise ObjectNotFoundError("Diary image not found") from exc
        metadata = stream.metadata or {}
        if metadata.get("user_id") != user_id:
            raise ObjectNotFoundError("Diary image not found")
        return DiaryImage(
            content_type=metadata["content_type"], data=await stream.read()
        )

    @staticmethod
    async def remove_image(
        image_id: PydanticObjectId, user_id: PydanticObjectId
    ) -> None:
        if await DiaryImageRepository.has_image(image_id, user_id):
            await DiaryImageRepository._bucket().delete(image_id)
