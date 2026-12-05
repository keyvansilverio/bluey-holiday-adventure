"""Initial schema for family profiles, device links, and cloud save states.

Revision ID: 0001_initial_schema
Revises:
Create Date: 2026-12-05 12:15:00
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "0001_initial_schema"
down_revision: Union[str, None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "family_profiles",
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("family_code", sa.String(length=24), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_family_profiles_family_code"), "family_profiles", ["family_code"], unique=True)

    op.create_table(
        "device_links",
        sa.Column("device_id", sa.String(length=128), nullable=False),
        sa.Column("platform", sa.String(length=32), nullable=False),
        sa.Column("profile_id", sa.String(length=36), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("last_seen_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["profile_id"], ["family_profiles.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("device_id"),
    )
    op.create_index(op.f("ix_device_links_profile_id"), "device_links", ["profile_id"], unique=False)

    op.create_table(
        "save_states",
        sa.Column("profile_id", sa.String(length=36), nullable=False),
        sa.Column("version", sa.Integer(), nullable=False),
        sa.Column("payload", sa.JSON(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["profile_id"], ["family_profiles.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("profile_id"),
    )


def downgrade() -> None:
    op.drop_table("save_states")
    op.drop_index(op.f("ix_device_links_profile_id"), table_name="device_links")
    op.drop_table("device_links")
    op.drop_index(op.f("ix_family_profiles_family_code"), table_name="family_profiles")
    op.drop_table("family_profiles")
