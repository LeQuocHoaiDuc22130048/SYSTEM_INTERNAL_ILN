-- V99: Hỗ trợ đăng nhập bằng Google cho tài khoản khách hàng (Google ID Token)
-- Cho phép tài khoản khách hàng đăng nhập Google không cần mật khẩu ban đầu (password_hash nullable)

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS google_sub VARCHAR(255),
    ADD COLUMN IF NOT EXISTS email VARCHAR(254);

ALTER TABLE users
    ALTER COLUMN password_hash DROP NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_users_google_sub_active
    ON users (google_sub)
    WHERE google_sub IS NOT NULL AND is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_users_email_active
    ON users (LOWER(email))
    WHERE email IS NOT NULL AND is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_customer_accounts_email_active
    ON customer_accounts (LOWER(email))
    WHERE email IS NOT NULL AND active = TRUE AND is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_customers_email_active
    ON customers (LOWER(email))
    WHERE email IS NOT NULL AND active = TRUE AND is_deleted = FALSE;
