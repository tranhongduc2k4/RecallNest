from pydantic import BaseModel, ConfigDict, Field, PositiveInt
from typing import Optional, List
from datetime import datetime

class CollectionCreate(BaseModel):
    name: str = Field(..., min_length=1, max_length=100, description="Tên bộ sưu tập không được để trống và tối đa 100 ký tự")
    cover_image: Optional[str] = None

class CollectionUpdate(BaseModel):
    name: str = Field(..., min_length=1, max_length=100, description="Tên mới của bộ sưu tập")
    cover_image: Optional[str] = None

class CollectionResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    name: str
    cover_image: Optional[str] = None
    recipe_count: int = 0
    created_at: Optional[datetime] = None

class RecipeSummary(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    recipe_name: Optional[str] = None
    image_url: Optional[str] = None

class CollectionDetailResponse(CollectionResponse):
    recipes: List[RecipeSummary] = []

class CollectionRecipeAdd(BaseModel):
    recipe_id: int

class NotebookRecipeUnsave(BaseModel):
    recipe_ids: list[PositiveInt] = Field(min_length=1)

class RecipeInCollectionsResponse(BaseModel):
    recipe_id: int
    collection_ids: List[int] = []
