"""Store a private, editable display name on the account."""

from alembic import op
import sqlalchemy as sa

revision = '0015'
down_revision = '0014'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column('users', sa.Column('display_name', sa.String(50), nullable=True))


def downgrade() -> None:
    op.drop_column('users', 'display_name')
