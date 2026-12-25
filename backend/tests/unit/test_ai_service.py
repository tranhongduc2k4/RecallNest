from io import BytesIO
from pathlib import Path
import sys
import unittest
from unittest.mock import MagicMock, call, patch

from fastapi import UploadFile

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from app.core.exceptions import CustomException
from app.modules.ai.service import AIService
from app.integrations.yolo import _get_model
from app.modules.recipes.schemas import RecipeChatRequest, RecipeSearchRequest


class AIServiceTests(unittest.TestCase):
    def test_gemini_falls_back_after_service_error_and_invalid_payload(self):
        with patch('app.integrations.gemini.get_settings') as settings:
            settings.return_value.gemini_models = ('primary', 'lite', 'backup')
            lite = MagicMock()
            lite.generate_content.return_value.text = '{"recipes":[]}'
            backup = MagicMock()
            backup.generate_content.return_value.text = (
                '{"recipes":[{"recipeName":"Canh bí","ingredients":["bí"],'
                '"instructions":["Nấu bí đến khi mềm"]}]}'
            )
            with (
                patch('app.integrations.gemini._get_model', side_effect=[
                    TimeoutError, lite, backup,
                ]) as get_model,
                patch('app.modules.ai.service.generate_food_image_url', return_value=None),
                patch('app.modules.ai.service.RecipeStatsService.record_recipe_scan') as scan,
            ):
                result = AIService.search_recipes_by_ingredients(
                    RecipeSearchRequest(ingredients=['bí']), MagicMock(),
                )
        self.assertEqual(get_model.call_args_list, [call('primary'), call('lite'), call('backup')])
        self.assertEqual([recipe.recipeName for recipe in result.recipes], ['Canh bí'])
        scan.assert_called_once()

    def test_gemini_failure_never_creates_a_recipe_or_scan_stat(self):
        image = UploadFile(filename='ingredient.jpg', file=BytesIO(b'image'))
        operations = (
            lambda: AIService.analyze_image([image], MagicMock()),
            lambda: AIService.chat_for_new_recipe(RecipeChatRequest(
                ingredients=['bí'], current_recipe='Canh bí', user_message='Đổi món',
            ), MagicMock()),
            lambda: AIService.search_recipes_by_ingredients(
                RecipeSearchRequest(ingredients=['bí']), MagicMock(),
            ),
        )
        with (
            patch('app.integrations.gemini._get_model', side_effect=RuntimeError),
            patch('app.modules.ai.service.analyze_food_image', return_value=[
                {'name': 'bí', 'probability': 90},
            ]),
            patch('app.modules.ai.service.RecipeStatsService.record_recipe_scan') as scan,
        ):
            for operation in operations:
                with self.assertRaises(CustomException) as error:
                    operation()
                self.assertEqual(error.exception.code, 'AI_PROVIDER_UNAVAILABLE')
                self.assertEqual(error.exception.status_code, 503)
            scan.assert_not_called()

    def test_invalid_gemini_recipes_are_rejected_without_recording_stats(self):
        model = MagicMock()
        payloads = (
            '{"recipes":[]}',
            '{"recipes":[{"recipeName":"Canh bí","ingredients":["bí"]}]}',
        )
        with (
            patch('app.integrations.gemini._get_model', return_value=model),
            patch('app.modules.ai.service.RecipeStatsService.record_recipe_scan') as scan,
        ):
            for payload in payloads:
                with self.subTest(payload=payload):
                    model.generate_content.return_value.text = payload
                    with self.assertRaises(CustomException) as error:
                        AIService.search_recipes_by_ingredients(
                            RecipeSearchRequest(ingredients=['bí']), MagicMock(),
                        )
                    self.assertEqual(error.exception.code, 'AI_INVALID_RESPONSE')
                    self.assertEqual(error.exception.status_code, 502)
            scan.assert_not_called()

    def test_no_recognized_ingredients_is_an_error(self):
        with patch('app.modules.ai.service.analyze_food_image', return_value=[]):
            with self.assertRaises(CustomException) as error:
                AIService.analyze_image([UploadFile(filename='empty.jpg', file=BytesIO(b'image'))], MagicMock())
        self.assertEqual(error.exception.code, 'NO_INGREDIENTS_DETECTED')

    def test_empty_upload_list_is_rejected_before_inference(self):
        with self.assertRaises(CustomException) as error:
            AIService.analyze_image([], MagicMock())
        self.assertEqual(error.exception.code, 'INVALID_IMAGE_COUNT')

    def test_invalid_image_is_reported_as_validation_error(self):
        with self.assertRaises(CustomException) as error:
            AIService.analyze_image([UploadFile(filename='bad.jpg', file=BytesIO(b'not an image'))], MagicMock())
        self.assertEqual(error.exception.code, 'INVALID_IMAGE')

    def test_missing_model_is_service_unavailable(self):
        _get_model.cache_clear()
        with patch('app.integrations.yolo.get_settings', return_value=MagicMock(yolo_model_path='missing-model.pt')):
            with self.assertRaises(CustomException) as error:
                _get_model()
        self.assertEqual(error.exception.status_code, 503)
        _get_model.cache_clear()
