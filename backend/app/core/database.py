from collections.abc import AsyncGenerator
from contextlib import asynccontextmanager

from beanie import init_beanie
from litestar import Litestar
from pymongo import AsyncMongoClient

from app.config import settings

MONGO_URL = settings.mongo_url
DATABASE_NAME = settings.database_name


@asynccontextmanager
async def db_lifespan(app: Litestar) -> AsyncGenerator[None, None]:
    client = AsyncMongoClient(MONGO_URL)
    database = client[DATABASE_NAME]

    await init_beanie(
        database=database,
        document_models=[],
    )

    yield

    await client.close()
