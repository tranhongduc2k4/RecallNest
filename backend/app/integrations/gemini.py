import logging
from functools import lru_cache
from typing import Annotated, TypeVar

from pydantic import BaseModel, Field, StringConstraints

from app.core.config import get_settings
from app.core.exceptions import CustomException


logger = logging.getLogger(__name__)
NonEmptyText = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1)]
ResultModel = TypeVar("ResultModel", bound=BaseModel)


class RecipeSuggestion(BaseModel):
    recipeName: NonEmptyText
    englishName: str = ""
    instructions: list[NonEmptyText] = Field(min_length=1)


class IngredientSuggestion(RecipeSuggestion):
    ingredients: list[NonEmptyText] = Field(min_length=1)


class RecipeSuggestions(BaseModel):
    recipes: list[IngredientSuggestion] = Field(min_length=1)


@lru_cache(maxsize=8)
def _get_model(model_name: str):
    import google.generativeai as genai

    settings = get_settings()
    if not settings.gemini_api_key:
        raise RuntimeError("GEMINI_API_KEY chưa được cấu hình")
    genai.configure(api_key=settings.gemini_api_key)
    return genai.GenerativeModel(model_name)


def _generate_suggestion(prompt: str, schema: type[ResultModel]) -> ResultModel:
    invalid_response = False
    for model_name in get_settings().gemini_models:
        try:
            response = _get_model(model_name).generate_content(
                prompt,
                generation_config={"response_mime_type": "application/json"},
                request_options={"timeout": 30, "retry": None},
            )
        except Exception as exc:
            logger.warning("Gemini model %s failed (%s)", model_name, type(exc).__name__)
            continue

        try:
            result = schema.model_validate_json(response.text)
        except (AttributeError, ValueError, TypeError) as exc:
            invalid_response = True
            logger.warning(
                "Gemini model %s returned an invalid recipe (%s)",
                model_name, type(exc).__name__,
            )
            continue

        logger.info("Gemini model %s generated a valid recipe response", model_name)
        return result

    if invalid_response:
        raise CustomException(
            "Dịch vụ AI trả về công thức không hợp lệ. Vui lòng thử lại.",
            "AI_INVALID_RESPONSE",
            502,
        )
    raise CustomException(
        "Dịch vụ gợi ý món ăn hiện không phản hồi. Vui lòng thử lại sau.",
        "AI_PROVIDER_UNAVAILABLE",
        503,
    )


def ask_gemini_for_recipe(ingredients_list: list) -> tuple[str, str, list[str]]:
    prompt = f"""
    Đóng vai trò là một Siêu đầu bếp chuyên gia ẩm thực Việt Nam.
    Người dùng vừa cung cấp cho bạn danh sách các nguyên liệu họ đang có: {', '.join(ingredients_list)}.

    Nhiệm vụ của bạn:
    1. Gợi ý 1 món ăn Việt Nam ngon nhất, thực tế và dễ nấu nhất từ các nguyên liệu trên.
    2. Dịch hoặc mô tả tên món sang tiếng Anh chính xác để dùng khi tìm ảnh.
    3. Có thể giả định trong bếp đã có sẵn các gia vị cơ bản.
    4. Nếu nguyên liệu không hợp nhau, chọn nhóm nguyên liệu phù hợp nhất.
    5. Viết hướng dẫn chi tiết, sinh động và dễ hiểu cho người mới bắt đầu.

    Chỉ trả về JSON theo đúng cấu trúc:
    {{
      "recipeName": "Tên món bằng tiếng Việt",
      "englishName": "Tên hoặc mô tả món bằng tiếng Anh",
      "instructions": ["Bước 1...", "Bước 2...", "Bước 3..."]
    }}
    """
    data = _generate_suggestion(prompt, RecipeSuggestion)
    return data.recipeName, data.englishName, data.instructions


def ask_gemini_for_new_recipe(
    ingredients_list: list[str], current_recipe: str, user_message: str
) -> tuple[str, str, list[str]]:
    prompt = f"""
    Bạn là một siêu đầu bếp. Khách hàng đang có các nguyên liệu: {', '.join(ingredients_list)}.
    Bạn vừa gợi ý món "{current_recipe}" nhưng khách hàng phản hồi: "{user_message}".

    Hãy gợi ý ngay một món ăn mới phù hợp với yêu cầu trên.
    Chỉ trả về JSON theo đúng cấu trúc:
    {{
      "recipeName": "Tên món mới bằng tiếng Việt",
      "englishName": "Tên hoặc mô tả món bằng tiếng Anh",
      "instructions": ["Bước 1...", "Bước 2...", "Bước 3..."]
    }}
    """
    data = _generate_suggestion(prompt, RecipeSuggestion)
    return data.recipeName, data.englishName, data.instructions


def ask_gemini_for_multiple_recipes(ingredients_list: list[str]) -> list[dict]:
    if not ingredients_list:
        return []

    prompt = f"""
    Đóng vai trò là một Siêu đầu bếp chuyên gia ẩm thực Việt Nam.
    Người dùng muốn nấu ăn từ danh sách nguyên liệu: {', '.join(ingredients_list)}.

    Hãy gợi ý 3 món ăn khác nhau, thực tế và phổ biến trong mâm cơm Việt Nam.
    Có thể giả định đã có gia vị cơ bản và bổ sung nguyên liệu phụ phổ biến.
    Với mỗi món, chỉ rõ nguyên liệu cần thiết và hướng dẫn nấu chi tiết.
    Chỉ trả về JSON theo đúng cấu trúc:
    {{
      "recipes": [
        {{
          "recipeName": "Tên món bằng tiếng Việt",
          "englishName": "Tên món bằng tiếng Anh",
          "ingredients": ["nguyên liệu"],
          "instructions": ["Bước 1...", "Bước 2...", "Bước 3..."]
        }}
      ]
    }}
    """
    data = _generate_suggestion(prompt, RecipeSuggestions)
    return [recipe.model_dump() for recipe in data.recipes]
