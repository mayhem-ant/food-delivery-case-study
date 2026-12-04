-- SQLite CLI. Run from the repository root against a new or in-memory database.
.bail on
PRAGMA foreign_keys = ON;
BEGIN;
CREATE TABLE users (
    user_id TEXT PRIMARY KEY, signup_date TEXT NOT NULL, city TEXT NOT NULL,
    acquisition_channel TEXT NOT NULL, is_premium INTEGER NOT NULL
);
CREATE TABLE restaurants (
    restaurant_id TEXT PRIMARY KEY, city TEXT NOT NULL, cuisine TEXT NOT NULL,
    avg_rating REAL NOT NULL, onboarding_date TEXT NOT NULL, commission_percentage INTEGER NOT NULL
);
CREATE TABLE orders (
    order_id TEXT NOT NULL, user_id TEXT NOT NULL REFERENCES users,
    restaurant_id TEXT NOT NULL REFERENCES restaurants, order_date TEXT NOT NULL,
    order_value REAL NOT NULL, discount_applied REAL NOT NULL, delivery_fee INTEGER NOT NULL,
    delivery_time_minutes REAL, is_cancelled INTEGER NOT NULL CHECK (is_cancelled IN (0,1)),
    payment_type TEXT NOT NULL, city TEXT NOT NULL
);
CREATE TABLE complaints (
    order_id TEXT NOT NULL, complaint_id TEXT PRIMARY KEY, complaint_type TEXT NOT NULL,
    complaint_date TEXT NOT NULL, resolution_time_hours INTEGER NOT NULL
);
.import --csv --skip 1 data/users.csv users
.import --csv --skip 1 data/restaurants.csv restaurants
.import --csv --skip 1 data/orders.csv orders
.import --csv --skip 1 data/complaints.csv complaints
UPDATE orders SET delivery_time_minutes = NULL WHERE delivery_time_minutes = '';
CREATE INDEX orders_by_id ON orders(order_id);
CREATE INDEX complaints_by_order ON complaints(order_id);
COMMIT;
