"""personas, fotos y búsqueda

Revision ID: 007
Revises: 006
Create Date: 2026-12-24

Agrupa las historias por quien las cuenta y permite buscarlas sin que
importen los acentos. Las fotos ya caben en media_assets.
"""

from alembic import op

revision = "007"
down_revision = "006"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        """
        CREATE TABLE people (
            id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            created_by  UUID REFERENCES users(id) ON DELETE SET NULL,
            name        TEXT NOT NULL,
            relation    TEXT NOT NULL DEFAULT '',
            created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
        );
        CREATE UNIQUE INDEX people_owner_name
            ON people (created_by, lower(name), lower(relation))
            WHERE created_by IS NOT NULL;

        ALTER TABLE stories ADD COLUMN person_id UUID
            REFERENCES people(id) ON DELETE SET NULL;
        CREATE INDEX stories_person_id ON stories (person_id);

        -- Las historias de cuentas borradas se quedan sin persona.
        INSERT INTO people (created_by, name, relation)
        SELECT DISTINCT ON (s.author_id, lower(btrim(s.narrator_name)),
                            lower(btrim(coalesce(s.narrator_relation, ''))))
            s.author_id, btrim(s.narrator_name),
            btrim(coalesce(s.narrator_relation, ''))
        FROM stories s
        JOIN users u ON u.id = s.author_id
        WHERE btrim(s.narrator_name) <> ''
            AND u.email <> 'cuenta-borrada@vocesdellugar.invalid'
        ORDER BY s.author_id, lower(btrim(s.narrator_name)),
                 lower(btrim(coalesce(s.narrator_relation, ''))), s.created_at;

        UPDATE stories s SET person_id = p.id
        FROM people p
        WHERE p.created_by = s.author_id
            AND lower(p.name) = lower(btrim(s.narrator_name))
            AND lower(p.relation) = lower(btrim(coalesce(s.narrator_relation, '')));

        CREATE EXTENSION IF NOT EXISTS unaccent;

        """
    )

    # Solo quedan palabras y espacios: así se separan fechas como 1936-1939 o
    # padre/madre, y ningún texto raro supera el límite de 1 MB de un tsvector.
    # Sin text() de por medio, para que «:alnum:» no se lea como parámetro.
    op.get_bind().exec_driver_sql(
        """
        CREATE FUNCTION voces_words(text) RETURNS text
            LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE
            AS $$ SELECT left(btrim(regexp_replace(
                public.unaccent('public.unaccent'::regdictionary, normalize($1, NFKC)),
                '[^[:alnum:]]+', ' ', 'g')), 100000) $$
        """
    )

    op.execute(
        """
        ALTER TABLE stories ADD COLUMN search tsvector GENERATED ALWAYS AS (
            to_tsvector('spanish'::regconfig, voces_words(
                title || ' ' || coalesce(narrator_name, '') || ' '
                || coalesce(body, '') || ' ' || coalesce(transcript, '')))
        ) STORED;
        """
    )


def downgrade() -> None:
    # La extensión unaccent se queda: puede usarla alguien más.
    op.execute(
        """
        ALTER TABLE stories DROP COLUMN search;
        DROP FUNCTION voces_words(text);
        ALTER TABLE stories DROP COLUMN person_id;
        DROP TABLE people;
        """
    )
