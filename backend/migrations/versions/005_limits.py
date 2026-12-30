"""límites: tamaño de los archivos e índices

Revision ID: 005
Revises: 004
Create Date: 2026-12-24

El tamaño de cada archivo permite sumar lo que ocupa cada cuenta. Los índices
cubren las historias recientes de un autor, los sitios vigilados de una cuenta y
las búsquedas de lugares por recuadro.
"""

from alembic import op

revision = "005"
down_revision = "004"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        """
        ALTER TABLE media_assets ADD COLUMN size_bytes BIGINT;

        CREATE INDEX idx_stories_author_created ON stories (author_id, created_at);
        CREATE INDEX idx_watched_places_user ON watched_places (user_id);
        CREATE INDEX idx_places_location_geometry ON places USING GIST ((location::geometry));
        """
    )


def downgrade() -> None:
    op.execute(
        """
        DROP INDEX idx_places_location_geometry;
        DROP INDEX idx_watched_places_user;
        DROP INDEX idx_stories_author_created;
        ALTER TABLE media_assets DROP COLUMN size_bytes;
        """
    )
