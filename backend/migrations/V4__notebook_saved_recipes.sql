CREATE TABLE IF NOT EXISTS notebook_saved_recipes (
    user_id INTEGER NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    recipe_id INTEGER NOT NULL REFERENCES recipes (id) ON DELETE CASCADE,
    PRIMARY KEY (user_id, recipe_id)
);

CREATE INDEX IF NOT EXISTS ix_notebook_saved_recipes_recipe_id ON notebook_saved_recipes (recipe_id);
