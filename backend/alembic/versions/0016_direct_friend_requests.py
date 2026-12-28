"""Store in-app friend requests addressed to a specific account."""

from alembic import op
import sqlalchemy as sa

revision = '0016'
down_revision = '0015'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        'friend_requests',
        sa.Column('id', sa.String(36), primary_key=True),
        sa.Column('sender_id', sa.String(36), sa.ForeignKey('users.id', ondelete='CASCADE'), nullable=False),
        sa.Column('recipient_id', sa.String(36), sa.ForeignKey('users.id', ondelete='CASCADE'), nullable=False),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
        sa.Column('expires_at', sa.DateTime(timezone=True), nullable=False),
        sa.Column('declined_at', sa.DateTime(timezone=True)),
        sa.UniqueConstraint('sender_id', 'recipient_id', name='uq_friend_requests_pair'),
        sa.CheckConstraint('sender_id <> recipient_id', name='ck_friend_requests_different_accounts'),
    )
    op.create_index('ix_friend_requests_recipient_id', 'friend_requests', ['recipient_id'])
    op.execute('ALTER TABLE friend_requests ENABLE ROW LEVEL SECURITY')
    op.execute('''DO $$ BEGIN
        IF EXISTS (SELECT FROM pg_roles WHERE rolname = 'anon') THEN REVOKE ALL ON friend_requests FROM anon; END IF;
        IF EXISTS (SELECT FROM pg_roles WHERE rolname = 'authenticated') THEN REVOKE ALL ON friend_requests FROM authenticated; END IF;
    END $$''')


def downgrade() -> None:
    op.drop_table('friend_requests')
