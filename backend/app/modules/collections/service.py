from sqlalchemy.orm import Session, selectinload, joinedload
from sqlalchemy import delete, func, insert, literal, select
from typing import List, Optional

from app.modules.collections.model import CollectionDB, CollectionRecipeDB, NotebookSavedRecipeDB
from app.modules.collections.schema import CollectionCreate, CollectionUpdate, CollectionDetailResponse, CollectionResponse
from app.modules.recipes.model import RecipeDB
from app.modules.users.model import UserDB

class CollectionService:
    @staticmethod
    def create_collection(db: Session, user_id: int, collection_in: CollectionCreate) -> CollectionResponse:
        db_collection = CollectionDB(
            user_id=user_id,
            name=collection_in.name.strip(),
            cover_image=collection_in.cover_image
        )
        db.add(db_collection)
        db.commit()
        db.refresh(db_collection)
        return CollectionResponse(
            id=db_collection.id,
            user_id=db_collection.user_id,
            name=db_collection.name,
            cover_image=db_collection.cover_image,
            recipe_count=0,
            created_at=db_collection.created_at
        )

    @staticmethod
    def get_user_collections(db: Session, user_id: int) -> List[CollectionResponse]:
        collections = db.query(CollectionDB).options(selectinload(CollectionDB.recipe_associations).joinedload(CollectionRecipeDB.recipe)).filter(CollectionDB.user_id == user_id).order_by(CollectionDB.id.desc()).all()
        
        result = []
        for col in collections:
            count = len(col.recipe_associations)
            
            cover_img = col.cover_image
            if not cover_img and count > 0:
                first_assoc = max(col.recipe_associations, key=lambda a: (a.added_at, a.id), default=None)
                if first_assoc and first_assoc.recipe and first_assoc.recipe.image_url:
                    cover_img = first_assoc.recipe.image_url
            
            result.append(CollectionResponse(
                id=col.id,
                user_id=col.user_id,
                name=col.name,
                cover_image=cover_img,
                recipe_count=count,
                created_at=col.created_at
            ))
        return result

    @staticmethod
    def get_collection_by_id(db: Session, collection_id: int, user_id: int) -> Optional[CollectionDB]:
        return db.query(CollectionDB).filter(
            CollectionDB.id == collection_id,
            CollectionDB.user_id == user_id
        ).first()

    @staticmethod
    def get_collection_detail(db: Session, collection_id: int, user_id: int) -> Optional[CollectionDetailResponse]:
        col = CollectionService.get_collection_by_id(db, collection_id, user_id)
        if not col:
            return None
            
        assocs = db.query(CollectionRecipeDB).options(joinedload(CollectionRecipeDB.recipe)).filter(
            CollectionRecipeDB.collection_id == col.id
        ).order_by(CollectionRecipeDB.added_at.desc()).all()
        
        recipes = [assoc.recipe for assoc in assocs if assoc.recipe]
        
        cover_img = col.cover_image
        if not cover_img and len(recipes) > 0 and recipes[0].image_url:
            cover_img = recipes[0].image_url
            
        return CollectionDetailResponse(
            id=col.id,
            user_id=col.user_id,
            name=col.name,
            cover_image=cover_img,
            recipe_count=len(recipes),
            created_at=col.created_at,
            recipes=recipes
        )

    @staticmethod
    def update_collection(db: Session, collection_id: int, user_id: int, collection_in: CollectionUpdate) -> Optional[CollectionResponse]:
        col = CollectionService.get_collection_by_id(db, collection_id, user_id)
        if not col:
            return None
        col.name = collection_in.name.strip()
        if collection_in.cover_image is not None:
            col.cover_image = collection_in.cover_image
        db.commit()
        db.refresh(col)

        assocs = db.query(CollectionRecipeDB).options(joinedload(CollectionRecipeDB.recipe)).filter(
            CollectionRecipeDB.collection_id == col.id
        ).order_by(CollectionRecipeDB.added_at.desc()).all()
        count = len(assocs)
        cover_img = col.cover_image
        if not cover_img and count > 0 and assocs[0].recipe and assocs[0].recipe.image_url:
            cover_img = assocs[0].recipe.image_url

        return CollectionResponse(
            id=col.id,
            user_id=col.user_id,
            name=col.name,
            cover_image=cover_img,
            recipe_count=count,
            created_at=col.created_at
        )

    @staticmethod
    def delete_collection(db: Session, collection_id: int, user_id: int) -> bool:
        CollectionService._lock_notebook(db, user_id)
        col = db.query(CollectionDB).filter(
            CollectionDB.id == collection_id,
            CollectionDB.user_id == user_id,
        ).with_for_update().first()
        if not col:
            return False

        saved_recipe_ids = select(NotebookSavedRecipeDB.recipe_id).where(NotebookSavedRecipeDB.user_id == user_id)
        recipes_to_keep = select(literal(user_id), CollectionRecipeDB.recipe_id).where(
            CollectionRecipeDB.collection_id == collection_id,
            CollectionRecipeDB.recipe_id.not_in(saved_recipe_ids),
        ).distinct()
        db.execute(insert(NotebookSavedRecipeDB).from_select(["user_id", "recipe_id"], recipes_to_keep))
        db.delete(col)
        db.commit()
        return True

    @staticmethod
    def add_recipe_to_collection(db: Session, collection_id: int, recipe_id: int, user_id: int) -> Optional[CollectionRecipeDB]:
        CollectionService._lock_notebook(db, user_id)
        col = CollectionService.get_collection_by_id(db, collection_id, user_id)
        if not col:
            return None
            
        recipe = db.query(RecipeDB).filter(RecipeDB.id == recipe_id).first()
        if not recipe:
            return None
            
        existing = db.query(CollectionRecipeDB).filter(
            CollectionRecipeDB.collection_id == collection_id,
            CollectionRecipeDB.recipe_id == recipe_id
        ).first()
        
        if existing:
            return existing
            
        assoc = CollectionRecipeDB(collection_id=collection_id, recipe_id=recipe_id)
        db.add(assoc)
        db.commit()
        db.refresh(assoc)
        return assoc

    @staticmethod
    def remove_recipe_from_collection(db: Session, collection_id: int, recipe_id: int, user_id: int) -> bool:
        CollectionService._lock_notebook(db, user_id)
        col = CollectionService.get_collection_by_id(db, collection_id, user_id)
        if not col:
            return False
            
        assoc = db.query(CollectionRecipeDB).filter(
            CollectionRecipeDB.collection_id == collection_id,
            CollectionRecipeDB.recipe_id == recipe_id
        ).first()
        
        if not assoc:
            return False
            
        db.delete(assoc)
        db.commit()
        return True

    @staticmethod
    def unsave_notebook_recipes(db: Session, user_id: int, recipe_ids: list[int]) -> None:
        CollectionService._lock_notebook(db, user_id)
        collection_ids = select(CollectionDB.id).where(CollectionDB.user_id == user_id)
        db.execute(
            delete(CollectionRecipeDB).where(
                CollectionRecipeDB.collection_id.in_(collection_ids),
                CollectionRecipeDB.recipe_id.in_(recipe_ids),
            )
        )
        db.execute(
            delete(NotebookSavedRecipeDB).where(
                NotebookSavedRecipeDB.user_id == user_id,
                NotebookSavedRecipeDB.recipe_id.in_(recipe_ids),
            )
        )
        db.commit()

    @staticmethod
    def _lock_notebook(db: Session, user_id: int) -> None:
        # Keep collection deletion from restoring a save while a concurrent request removes it.
        db.execute(select(UserDB.id).where(UserDB.id == user_id).with_for_update()).scalar_one_or_none()

    @staticmethod
    def get_collection_ids_for_recipe(db: Session, user_id: int, recipe_id: int) -> Optional[List[int]]:
        recipe = db.query(RecipeDB).filter(RecipeDB.id == recipe_id).first()
        if not recipe:
            return None

        cols = db.query(CollectionDB.id).join(
            CollectionRecipeDB, CollectionDB.id == CollectionRecipeDB.collection_id
        ).filter(
            CollectionDB.user_id == user_id,
            CollectionRecipeDB.recipe_id == recipe_id
        ).all()
        return [c[0] for c in cols]

    @staticmethod
    def get_notebook_recipes(db: Session, user_id: int) -> List[RecipeDB]:
        collection_recipe_ids = select(CollectionRecipeDB.recipe_id).join(
            CollectionDB, CollectionRecipeDB.collection_id == CollectionDB.id
        ).where(CollectionDB.user_id == user_id)
        saved_recipe_ids = select(NotebookSavedRecipeDB.recipe_id).where(NotebookSavedRecipeDB.user_id == user_id)
        return db.query(RecipeDB).filter(
            RecipeDB.id.in_(collection_recipe_ids.union_all(saved_recipe_ids))
        ).order_by(RecipeDB.id.desc()).all()
