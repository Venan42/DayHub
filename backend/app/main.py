from collections.abc import AsyncGenerator
from contextlib import asynccontextmanager

from beanie import init_beanie
from litestar import Litestar
from litestar.config.cors import CORSConfig
from pymongo import AsyncMongoClient

from app.config import settings
from app.modules.auth.controllers import AuthController
from app.modules.auth.models import User
from app.modules.diary.controllers import DiaryController
from app.modules.diary.models import DiaryEntry
from app.modules.finance.controllers import FinanceController
from app.modules.finance.models import (
    CreditCard,
    CreditCardInvoice,
    Income,
    Outcome,
    PiggyBank,
    Plan,
    PlanItem,
    Subscription,
    Wallet,
)

cors_config = CORSConfig(
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@asynccontextmanager
async def db_lifespan(app: Litestar) -> AsyncGenerator[None, None]:
    client = AsyncMongoClient(settings.mongo_url)
    database = client[settings.database_name]

    await init_beanie(
        database=database,
        document_models=[
            User,
            Wallet,
            CreditCard,
            CreditCardInvoice,
            Subscription,
            PiggyBank,
            Income,
            Outcome,
            Plan,
            PlanItem,
            DiaryEntry,
        ],
    )

    yield

    await client.close()


app = Litestar(
    route_handlers=[AuthController, FinanceController, DiaryController],
    cors_config=cors_config,
    lifespan=[db_lifespan],
)
