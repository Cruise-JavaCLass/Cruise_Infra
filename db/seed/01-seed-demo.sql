-- =============================================================================
-- Cruise Management System - Idempotent Demo Seed (Users & Sample Passengers)
-- Executed automatically by cruise-seed after auth & activity schemas exist.
-- Expects psql variable :seed_admin_password (via -v seed_admin_password=...).
-- =============================================================================

-- 1. Seed initial operational crew & admin accounts (only if not already present)
INSERT INTO users (
    username,
    password_hash,
    full_name,
    email,
    role,
    active,
    created_at,
    updated_at
)
VALUES
    ('admin', crypt(:'seed_admin_password', gen_salt('bf', 10)), 'Huy Trần Gia', 'admin@grandpearlvoyager.com', 'SYSTEM_ADMIN', true, NOW(), NOW()),
    ('ops.manager', crypt(:'seed_admin_password', gen_salt('bf', 10)), 'Nguyễn Văn Điều Hành', 'ops.manager@grandpearlvoyager.com', 'OPERATIONS_MANAGER', true, NOW(), NOW()),
    ('coordinator', crypt(:'seed_admin_password', gen_salt('bf', 10)), 'Lê Hàng Hải', 'coordinator@grandpearlvoyager.com', 'ITINERARY_COORDINATOR', true, NOW(), NOW())
ON CONFLICT (username) DO NOTHING;

-- 2. Seed sample passengers matching PosFolioSeeder cabins (402, 718, 505, 812, 304) & LoginPage quick-select
INSERT INTO passengers (
    id,
    tour_id,
    booking_code,
    full_name,
    email,
    phone_number,
    cabin_number,
    cabin_category,
    rfid_tag,
    qr_code,
    tour_package,
    ble_zone,
    registration_status,
    check_in_status,
    boarded_at,
    is_vip,
    health_declaration_completed,
    folio_status,
    active,
    created_at,
    updated_at
)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 1, 'BK-1026', 'Nguyễn Văn Minh', 'minh.nguyen@cruise.com', '0901234567', '402', 'VIP Ban công', 'RFID-99412', 'QR-99412', 'All-Inclusive VIP', 'Zone A - Sky Lounge', 'CONFIRMED', 'BOARDED', '2026-10-15T08:30:00Z', true, true, 'ACTIVE', true, NOW(), NOW()),
    (2, 1, 'BK-2026', 'Trần Thị Thu Thảo', 'thao.tran@cruise.com', '0912345678', '718', 'Suite Hoàng Gia', 'RFID-99413', 'QR-99413', 'All-Inclusive VIP', 'Zone C - Pool Deck', 'CONFIRMED', 'BOARDED', '2026-10-15T08:45:00Z', true, true, 'ACTIVE', true, NOW(), NOW()),
    (3, 1, 'BK-3026', 'Lê Hoàng Nam', 'nam.le@cruise.com', '0923456789', '505', 'Tiêu chuẩn', 'RFID-88102', 'QR-88102', 'Classic Cruise', 'Zone B - Main Dining', 'CONFIRMED', 'BOARDED', '2026-10-15T09:10:00Z', false, true, 'ACTIVE', true, NOW(), NOW()),
    (4, 1, 'BK-4026', 'Phạm Hồng Ánh', 'anh.pham@cruise.com', '0934567890', '812', 'Oceanview', 'RFID-77291', 'QR-77291', 'Premium Tour', 'Zone E - Theater', 'PENDING', 'NOT_CHECKED_IN', NULL, false, false, 'ACTIVE', true, NOW(), NOW()),
    (5, 1, 'BK-5026', 'Đỗ Quốc Bảo', 'bao.do@cruise.com', '0945678901', '304', 'Tiêu chuẩn', 'RFID-66230', 'QR-66230', 'Classic Cruise', 'Chưa cập nhật', 'CANCELLED', 'NOT_CHECKED_IN', NULL, false, false, 'ACTIVE', true, NOW(), NOW()),
    (6, 2, 'BK-6026', 'Vũ Hoàng Nam', 'nam.vu@cruise.com', '0956789012', '601', 'Ban công', 'RFID-55201', 'QR-55201', 'Deluxe Sunset', 'Zone D - Spa', 'CONFIRMED', 'BOARDED', '2026-10-20T10:00:00Z', false, true, 'ACTIVE', true, NOW(), NOW())
ON CONFLICT (id) DO NOTHING;

SELECT setval(pg_get_serial_sequence('passengers', 'id'), COALESCE((SELECT MAX(id) FROM passengers), 1));
