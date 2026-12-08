import asyncio
import os
import sys
from unittest.mock import patch

from aiogram import Dispatcher
from aiogram.client.session.aiohttp import AiohttpSession
from aiogram.methods import DeleteWebhook, GetMe, SendMessage
from aiogram.types import Message, Update, User

from app import main
from bot.services.stats_service import StatsService
from config import get_settings
from data.models import QuestionSnapshot
from data.runtime import build_runtime_components


USER_ID = 10101


async def telegram_reply(session, bot, method, timeout=None):
    if isinstance(method, DeleteWebhook):
        return True
    if isinstance(method, GetMe):
        return User(id=bot.id, is_bot=True, first_name="Нейровыся", username="lab1_bot")
    if isinstance(method, SendMessage):
        print("Бот отправил ответ на /start")
        return Message.model_validate(
            {"message_id": 2, "date": 1700000000, "chat": {"id": method.chat_id, "type": "private"}},
            context={"bot": bot},
        )
    raise AssertionError(f"Неожиданный запрос к Telegram: {type(method).__name__}")


async def send_start(dispatcher, bot):
    update = Update.model_validate(
        {
            "update_id": 1,
            "message": {
                "message_id": 1,
                "date": 1700000000,
                "chat": {"id": USER_ID, "type": "private"},
                "from": {"id": USER_ID, "first_name": "Ученик", "is_bot": False},
                "text": "/start",
                "entities": [{"type": "bot_command", "offset": 0, "length": 6}],
            },
        },
        context={"bot": bot},
    )
    await dispatcher.feed_update(bot, update)


def check_progress(mode):
    runtime = build_runtime_components(get_settings(require_bot_token=False))
    try:
        repos = runtime.repositories
        stats = StatsService(repos.user_repository, repos.stats_repository, repos.question_repository)
        if mode == "write":
            question = repos.question_repository.get_question_by_uid("ITMO-001")
            assert question is not None, "Тестовый вопрос не загрузился"
            stats.record_answer(
                user_id=USER_ID,
                question_id=question.id,
                session_id="lab1",
                question_snapshot=QuestionSnapshot(
                    source_question_id=question.id,
                    source_csv_number=question.csv_number,
                    block_name=question.block_name,
                    topic_name=question.topic_name,
                    broad_topic_name=question.broad_topic_name,
                    question_kind=question.question_kind,
                    question_text=question.question_text,
                    correct_answer_text=question.correct_answer_text,
                    course_id=question.course_id,
                ),
                selected_option_text=question.correct_answer_text,
                is_correct=True,
                mode="random",
                course_id=question.course_id,
            )

        progress = stats.get_user_stats(USER_ID)
        assert progress.total_answers == 1 and progress.correct_answers == 1, "Ответ не найден в базе"
        print("Ответ записан" if mode == "write" else "После пересоздания: 1 ответ из 1 правильный")
    finally:
        runtime.close()


if __name__ == "__main__":
    mode = sys.argv[1]
    assert mode in {"write", "read"}
    if mode == "write":
        with (
            patch.dict(os.environ, {"BOT_TOKEN": "99999:lab1_test"}),
            patch.object(AiohttpSession, "make_request", autospec=True, side_effect=telegram_reply) as request,
            patch.object(Dispatcher, "start_polling", send_start),
        ):
            asyncio.run(asyncio.wait_for(main(), timeout=20))
        assert any(isinstance(call.args[2], SendMessage) for call in request.await_args_list), "Бот не ответил"
    check_progress(mode)
