"""Add private friendships and one-use friend invites."""

from alembic import op
import sqlalchemy as sa

revision = '0014'
down_revision = '0013'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        'friend_invites',
        sa.Column('user_id', sa.String(36), sa.ForeignKey('users.id', ondelete='CASCADE'), primary_key=True),
        sa.Column('code', sa.String(32), nullable=False, unique=True),
        sa.Column('expires_at', sa.DateTime(timezone=True), nullable=False),
    )
    op.create_table(
        'friendships',
        sa.Column('first_id', sa.String(36), sa.ForeignKey('users.id', ondelete='CASCADE'), primary_key=True),
        sa.Column('second_id', sa.String(36), sa.ForeignKey('users.id', ondelete='CASCADE'), primary_key=True),
        sa.Column('challenge_start', sa.Date(), nullable=False),
        sa.CheckConstraint('first_id < second_id', name='ck_friendships_order'),
    )
    op.create_index('ix_friendships_second_id', 'friendships', ['second_id'])
    for name in ('friendships', 'friend_invites'):
        op.execute(f'ALTER TABLE {name} ENABLE ROW LEVEL SECURITY')
        op.execute(f'''DO $$ BEGIN
            IF EXISTS (SELECT FROM pg_roles WHERE rolname = 'anon') THEN REVOKE ALL ON {name} FROM anon; END IF;
            IF EXISTS (SELECT FROM pg_roles WHERE rolname = 'authenticated') THEN REVOKE ALL ON {name} FROM authenticated; END IF;
        END $$''')


def downgrade() -> None:
    op.drop_table('friendships')
    op.drop_table('friend_invites')
