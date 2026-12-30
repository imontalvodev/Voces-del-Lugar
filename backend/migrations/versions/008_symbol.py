"""la cosa que recuerda cada historia

Revision ID: 008
Revises: 007
Create Date: 2026-12-24

En el mapa cada historia se ve como un objeto que elige quien la cuenta. Las
que ya estaban reciben uno según su tipo. La lista de objetos la valida la API,
no la base, para poder añadir dibujos sin migrar.
"""

from alembic import op

revision = "008"
down_revision = "007"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        """
        ALTER TABLE stories ADD COLUMN symbol TEXT;
        UPDATE stories SET symbol = CASE category
            WHEN 'anecdota' THEN 'taza'
            WHEN 'leyenda' THEN 'luna'
            WHEN 'oficio' THEN 'tijeras'
            WHEN 'tradicion' THEN 'farolillo'
            WHEN 'evento' THEN 'campana'
            ELSE 'libro'
        END;
        ALTER TABLE stories ALTER COLUMN symbol SET NOT NULL;
        """
    )


def downgrade() -> None:
    op.execute("ALTER TABLE stories DROP COLUMN symbol")
