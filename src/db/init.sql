-- Initialize a fresh Commerce database and load demo data.

BEGIN;
CREATE TABLE public.products (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL,
    description text NOT NULL,
    old_price numeric(10, 2),
    current_price numeric(10, 2) NOT NULL,
    category text NOT NULL,
    image text NOT NULL
);

CREATE TABLE public.categories (
    name text PRIMARY KEY CHECK (btrim(name) <> '')
);

-- Register the supplied seed categories and any categories already in use.
INSERT INTO public.categories (name)
VALUES ('Electronics'), ('Wearables'), ('Fashion'), ('Home'), ('Kitchen'), ('Sports');

INSERT INTO public.categories (name)
SELECT DISTINCT category
FROM public.products
ON CONFLICT (name) DO NOTHING;

ALTER TABLE public.products
    ADD COLUMN stock_quantity integer NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
    ADD COLUMN is_active boolean NOT NULL DEFAULT true,
    ADD CONSTRAINT products_current_price_nonnegative CHECK (current_price >= 0),
    ADD CONSTRAINT products_old_price_above_current
        CHECK (old_price IS NULL OR old_price > current_price),
    ADD CONSTRAINT products_category_fkey
        FOREIGN KEY (category) REFERENCES public.categories (name) ON UPDATE CASCADE;

CREATE INDEX products_category_idx ON public.products (category);

CREATE TABLE public.users (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL CHECK (btrim(name) <> ''),
    email text NOT NULL CHECK (email = btrim(email) AND email <> ''),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX users_email_unique_idx ON public.users (lower(email));

CREATE TABLE public.addresses (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id integer NOT NULL REFERENCES public.users (id) ON DELETE CASCADE,
    recipient text NOT NULL CHECK (btrim(recipient) <> ''),
    line1 text NOT NULL CHECK (btrim(line1) <> ''),
    line2 text,
    city text NOT NULL CHECK (btrim(city) <> ''),
    postal_code text,
    country_code text NOT NULL CHECK (country_code ~ '^[A-Z]{2}$')
);

CREATE INDEX addresses_user_id_idx ON public.addresses (user_id);

CREATE TABLE public.orders (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id integer NOT NULL REFERENCES public.users (id),
    status text NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'confirmed', 'shipped', 'delivered', 'cancelled')),
    currency text NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
    subtotal numeric(12, 2) NOT NULL CHECK (subtotal >= 0),
    -- Copy the shipping fields at checkout so saved address edits never change an order.
    shipping_address jsonb NOT NULL CHECK (
        jsonb_typeof(shipping_address) = 'object'
        AND shipping_address ?& ARRAY['recipient', 'line1', 'city', 'country_code']
    ),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX orders_user_created_at_idx ON public.orders (user_id, created_at DESC);

CREATE TABLE public.order_items (
    order_id integer NOT NULL REFERENCES public.orders (id) ON DELETE CASCADE,
    product_id integer NOT NULL REFERENCES public.products (id),
    -- Snapshot the name and unit price because the catalogue can change.
    product_name text NOT NULL CHECK (btrim(product_name) <> ''),
    unit_price numeric(10, 2) NOT NULL CHECK (unit_price >= 0),
    quantity integer NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (order_id, product_id)
);

CREATE INDEX order_items_product_id_idx ON public.order_items (product_id);

COMMIT;

-- Demo data for the Commerce v2 schema. Run in the commerce database.
-- Re-running the script skips existing fixtures and preserves their values.
-- Product prices and people are fictional. Product images are hosted by DummyJSON.
-- Stock represents inventory remaining after the sample orders.

BEGIN;

-- 1. Catalogue and stock.
WITH seed (name, description, old_price, current_price, category, image, stock_quantity) AS (
  VALUES
    ('Compact Smart Speaker', 'A compact smart speaker for music and everyday listening.', 99.99, 79.99, 'Electronics', 'https://cdn.dummyjson.com/product-images/mobile-accessories/amazon-echo-plus/1.webp', 12),
    ('Wireless Earbuds with Charging Case', 'Compact wireless earbuds with a pocket-sized charging case.', 89.99, 69.99, 'Electronics', 'https://cdn.dummyjson.com/product-images/mobile-accessories/apple-airpods/1.webp', 24),
    ('Silver Over-Ear Headphones', 'Over-ear headphones with cushioned ear cups and a silver finish.', 299.99, 249.99, 'Electronics', 'https://cdn.dummyjson.com/product-images/mobile-accessories/apple-airpods-max-silver/1.webp', 5),
    ('Mini Smart Speaker', 'A small fabric-covered speaker for a desk or bedside table.', NULL, 79.99, 'Electronics', 'https://cdn.dummyjson.com/product-images/mobile-accessories/apple-homepod-mini-cosmic-grey/1.webp', 8),
    ('Brown Leather Strap Watch', 'An everyday analogue watch with a brown leather strap.', 64.99, 49.99, 'Wearables', 'https://cdn.dummyjson.com/product-images/mens-watches/brown-leather-belt-watch/1.webp', 15),
    ('Silver Dress Watch', 'A classic analogue watch with a silver-tone bracelet.', NULL, 115.00, 'Wearables', 'https://cdn.dummyjson.com/product-images/mens-watches/longines-master-collection/1.webp', 6),
    ('Classic Date Watch', 'An analogue wristwatch with a date window and a metal bracelet.', 159.00, 129.00, 'Wearables', 'https://cdn.dummyjson.com/product-images/mens-watches/rolex-datejust/1.webp', 0),
    ('Gold-Tone Smartwatch', 'A smartwatch with a gold-tone case for daily activity tracking.', 179.99, 149.99, 'Wearables', 'https://cdn.dummyjson.com/product-images/mobile-accessories/apple-watch-series-4-gold/1.webp', 9),
    ('Red and Black High-Top Trainers', 'High-top trainers with red and black panels and a lace-up fit.', 99.99, 79.99, 'Fashion', 'https://cdn.dummyjson.com/product-images/mens-shoes/nike-air-jordan-1-red-and-black/1.webp', 14),
    ('Retro Running Trainers', 'Retro-inspired trainers with a mixed-panel upper.', NULL, 64.99, 'Fashion', 'https://cdn.dummyjson.com/product-images/mens-shoes/puma-future-rider-trainers/1.webp', 18),
    ('Off-White and Red Trainers', 'Casual off-white trainers with red accents.', 69.99, 54.99, 'Fashion', 'https://cdn.dummyjson.com/product-images/mens-shoes/sports-sneakers-off-white-&-red/1.webp', 11),
    ('White Faux-Leather Backpack', 'A compact white backpack for everyday essentials.', NULL, 34.99, 'Fashion', 'https://cdn.dummyjson.com/product-images/womens-bags/white-faux-leather-backpack/1.webp', 7),
    ('Family Tree Photo Frame', 'A decorative photo frame for displaying family pictures.', 24.99, 19.99, 'Home', 'https://cdn.dummyjson.com/product-images/home-decoration/family-tree-photo-frame/1.webp', 22),
    ('Decorative Potted Plant', 'A small decorative plant for shelves and side tables.', NULL, 14.99, 'Home', 'https://cdn.dummyjson.com/product-images/home-decoration/house-showpiece-plant/1.webp', 10),
    ('Indoor Plant Pot', 'An indoor planter for a small houseplant.', NULL, 9.99, 'Home', 'https://cdn.dummyjson.com/product-images/home-decoration/plant-pot/1.webp', 16),
    ('Table Lamp', 'A decorative table lamp for a bedside table or desk.', 45.00, 35.00, 'Home', 'https://cdn.dummyjson.com/product-images/home-decoration/table-lamp/1.webp', 5),
    ('Bamboo Spatula', 'A lightweight bamboo utensil for stirring and serving.', NULL, 4.50, 'Kitchen', 'https://cdn.dummyjson.com/product-images/kitchen-accessories/bamboo-spatula/1.webp', 35),
    ('Black Kitchen Whisk', 'A hand whisk for mixing batters, sauces, and dressings.', 8.99, 6.99, 'Kitchen', 'https://cdn.dummyjson.com/product-images/kitchen-accessories/black-whisk/1.webp', 20),
    ('Carbon Steel Wok', 'A deep carbon steel pan for stir-frying vegetables and noodles.', 39.99, 29.99, 'Kitchen', 'https://cdn.dummyjson.com/product-images/kitchen-accessories/carbon-steel-wok/1.webp', 4),
    ('Yellow Citrus Press', 'A handheld press for squeezing lemons and limes.', NULL, 8.50, 'Kitchen', 'https://cdn.dummyjson.com/product-images/kitchen-accessories/citrus-squeezer-yellow/1.webp', 30),
    ('American Football', 'A textured ball for throwing drills and casual games.', 24.99, 18.99, 'Sports', 'https://cdn.dummyjson.com/product-images/sports-accessories/american-football/1.webp', 12),
    ('Basketball', 'A textured basketball for practice and casual games.', NULL, 21.99, 'Sports', 'https://cdn.dummyjson.com/product-images/sports-accessories/basketball/1.webp', 0),
    ('Cricket Bat', 'A cricket bat for batting practice and recreational matches.', 49.99, 39.99, 'Sports', 'https://cdn.dummyjson.com/product-images/sports-accessories/cricket-bat/1.webp', 7),
    ('Tennis Racket', 'A recreational racket with a wrapped grip.', 54.99, 44.99, 'Sports', 'https://cdn.dummyjson.com/product-images/sports-accessories/tennis-racket/1.webp', 15)
)
INSERT INTO public.products (name, description, old_price, current_price, category, image, stock_quantity)
SELECT seed.name, seed.description, seed.old_price, seed.current_price, seed.category,
       seed.image, seed.stock_quantity
FROM seed
WHERE NOT EXISTS (
    SELECT 1
    FROM public.products AS existing
    WHERE existing.name = seed.name AND existing.category = seed.category
);

-- 2. Customers. These are demo profiles.
INSERT INTO public.users (name, email)
VALUES ('Maya Patel', 'maya@commerce.example'),
       ('Alex Morgan', 'alex@commerce.example'),
       ('Sam Wilson', 'sam@commerce.example')
ON CONFLICT (lower(email)) DO NOTHING;

-- 3. Saved addresses.
WITH seed (email, recipient, line1, city, postal_code, country_code) AS (
    VALUES ('maya@commerce.example', 'Maya Patel', '10 Demo Lane', 'London', 'ZZ1 1ZZ', 'GB'),
           ('alex@commerce.example', 'Alex Morgan', '24 Sample Road', 'Bristol', 'ZZ2 2ZZ', 'GB'),
           ('sam@commerce.example', 'Sam Wilson', '7 Example Street', 'Manchester', 'ZZ3 3ZZ', 'GB')
)
INSERT INTO public.addresses (user_id, recipient, line1, city, postal_code, country_code)
SELECT users.id, seed.recipient, seed.line1, seed.city, seed.postal_code, seed.country_code
FROM seed
JOIN public.users AS users ON lower(users.email) = seed.email
WHERE NOT EXISTS (
    SELECT 1
    FROM public.addresses AS existing
    WHERE existing.user_id = users.id AND existing.line1 = seed.line1
);

-- 4. Two orders and their line items. The timestamps identify these demo orders
-- on repeat runs. Prices are historical fixtures in GBP.
WITH fixtures (email, line1, placed_at, status, product_name, category, unit_price, quantity) AS (
    VALUES
        ('maya@commerce.example', '10 Demo Lane', TIMESTAMPTZ '2026-12-10 12:00:00+00',
         'delivered', 'Wireless Earbuds with Charging Case', 'Electronics', 69.99, 1),
        ('maya@commerce.example', '10 Demo Lane', TIMESTAMPTZ '2026-12-10 12:00:00+00',
         'delivered', 'Bamboo Spatula', 'Kitchen', 4.50, 2),
        ('alex@commerce.example', '24 Sample Road', TIMESTAMPTZ '2026-12-20 15:30:00+00',
         'confirmed', 'Basketball', 'Sports', 21.99, 1)
), lines AS (
    SELECT users.id AS user_id, product.id AS product_id, fixtures.*, address.shipping_address
    FROM fixtures
    JOIN public.users AS users ON lower(users.email) = fixtures.email
    JOIN LATERAL (
        SELECT jsonb_build_object(
            'recipient', a.recipient,
            'line1', a.line1,
            'line2', a.line2,
            'city', a.city,
            'postal_code', a.postal_code,
            'country_code', a.country_code
        ) AS shipping_address
        FROM public.addresses AS a
        WHERE a.user_id = users.id AND a.line1 = fixtures.line1
        ORDER BY a.id
        LIMIT 1
    ) AS address ON true
    JOIN LATERAL (
        SELECT p.id
        FROM public.products AS p
        WHERE p.name = fixtures.product_name AND p.category = fixtures.category
        ORDER BY p.id
        LIMIT 1
    ) AS product ON true
), new_orders AS (
    INSERT INTO public.orders (user_id, status, currency, subtotal, shipping_address, created_at)
    SELECT user_id, status, 'GBP', SUM(unit_price * quantity), shipping_address, placed_at
    FROM lines
    WHERE NOT EXISTS (
        SELECT 1
        FROM public.orders AS existing
        WHERE existing.user_id = lines.user_id AND existing.created_at = lines.placed_at
    )
    GROUP BY user_id, status, shipping_address, placed_at
    RETURNING id, user_id, created_at
)
INSERT INTO public.order_items (order_id, product_id, product_name, unit_price, quantity)
SELECT new_orders.id, lines.product_id, lines.product_name, lines.unit_price, lines.quantity
FROM new_orders
JOIN lines ON lines.user_id = new_orders.user_id AND lines.placed_at = new_orders.created_at;

COMMIT;
