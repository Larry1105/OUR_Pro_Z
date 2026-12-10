"""Add bio_analysis JSONB column to portfolio_summary."""
from alembic import op

revision = "0005_bio_analysis"
down_revision = "0004_signup_onboarding_scoring"
branch_labels = None
depends_on = None


def upgrade():
    op.execute("""
        ALTER TABLE dalrigi.portfolio_summary
            ADD COLUMN bio_analysis JSONB
    """)


def downgrade():
    op.execute("""
        ALTER TABLE dalrigi.portfolio_summary
            DROP COLUMN bio_analysis
    """)
