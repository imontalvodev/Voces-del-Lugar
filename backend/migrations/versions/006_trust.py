"""confianza: denuncias, recuperar la contraseña y zona aproximada

Revision ID: 006
Revises: 005
Create Date: 2026-12-24

Permite denunciar y retirar historias, anotar quién dio el consentimiento,
guardar lugares aproximados y cambiar la contraseña con un código. El lugar
sobrevive a la cuenta que lo creó.
"""

from alembic import op

revision = "006"
down_revision = "005"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        """
        ALTER TABLE users ADD COLUMN token_version INTEGER NOT NULL DEFAULT 0;
        ALTER TABLE places ADD COLUMN approximate BOOLEAN NOT NULL DEFAULT false;
        ALTER TABLE stories ADD COLUMN consent_by TEXT
            CHECK (consent_by IN ('self', 'narrator', 'family'));

        ALTER TABLE stories DROP CONSTRAINT stories_review_reason_check;
        ALTER TABLE stories ADD CONSTRAINT stories_review_reason_check
            CHECK (review_reason IN (
                'awaiting_media', 'link', 'contact', 'language', 'many', 'unpublished',
                'reported', 'withdrawn'));

        ALTER TABLE places DROP CONSTRAINT places_created_by_fkey;
        ALTER TABLE places ADD CONSTRAINT places_created_by_fkey
            FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL;

        CREATE TABLE password_resets (
            user_id     UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
            nonce       TEXT NOT NULL,
            attempts    INTEGER NOT NULL DEFAULT 0,
            expires_at  TIMESTAMPTZ NOT NULL
        );

        CREATE TABLE deleted_stories (
            id          UUID PRIMARY KEY,
            deleted_at  TIMESTAMPTZ NOT NULL DEFAULT now()
        );

        CREATE TABLE story_reports (
            id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            story_id      UUID NOT NULL REFERENCES stories(id) ON DELETE CASCADE,
            reporter_id   UUID REFERENCES users(id) ON DELETE SET NULL,
            reporter_key  TEXT NOT NULL,
            ip_key        TEXT NOT NULL,
            reason        TEXT NOT NULL CHECK (reason IN
                ('family', 'false', 'offensive', 'personal_data', 'spam', 'other')),
            detail        TEXT,
            created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
            resolved_at   TIMESTAMPTZ,
            UNIQUE (story_id, reporter_key)
        );
        """
    )


def downgrade() -> None:
    op.execute(
        """
        DROP TABLE story_reports;
        DROP TABLE deleted_stories;
        DROP TABLE password_resets;

        -- Siguen escondidas: 'unpublished' tampoco se publica sola.
        UPDATE stories SET review_reason = 'unpublished'
            WHERE review_reason IN ('reported', 'withdrawn');
        ALTER TABLE stories DROP CONSTRAINT stories_review_reason_check;
        ALTER TABLE stories ADD CONSTRAINT stories_review_reason_check
            CHECK (review_reason IN (
                'awaiting_media', 'link', 'contact', 'language', 'many', 'unpublished'));

        ALTER TABLE places DROP CONSTRAINT places_created_by_fkey;
        ALTER TABLE places ADD CONSTRAINT places_created_by_fkey
            FOREIGN KEY (created_by) REFERENCES users(id);

        ALTER TABLE stories DROP COLUMN consent_by;
        ALTER TABLE places DROP COLUMN approximate;
        ALTER TABLE users DROP COLUMN token_version;
        """
    )
