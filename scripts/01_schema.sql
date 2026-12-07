CREATE TABLE halls (
    hall_id SERIAL PRIMARY KEY,
    hall_number INT NOT NULL UNIQUE,
    total_seats INT NOT NULL CHECK (total_seats > 0),
    screen_type VARCHAR(20) NOT NULL CHECK (screen_type IN ('обычный', 'IMAX', '4DX')),
    sound_system VARCHAR(50) NOT NULL
);

CREATE TABLE movies (
    movie_id SERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    genre VARCHAR(100) NOT NULL,
    duration_minutes INT NOT NULL CHECK (duration_minutes > 0),
    age_rating INT NOT NULL CHECK (age_rating > -1),
    premiere_date DATE NOT NULL,
    end_date DATE CHECK (end_date >= premiere_date)
);

CREATE TABLE sessions (
    session_id SERIAL PRIMARY KEY,
    movie_id INT NOT NULL REFERENCES movies(movie_id) ON DELETE CASCADE,
    hall_id INT NOT NULL REFERENCES halls(hall_id) ON DELETE RESTRICT,
    start_time TIMESTAMP NOT NULL,
    base_price NUMERIC(10, 2) NOT NULL CHECK (base_price >= 0)
);

CREATE TABLE viewers (
    viewer_id SERIAL PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    birth_date DATE NOT NULL,
    phone VARCHAR(20) UNIQUE,
    loyalty_points INT NOT NULL DEFAULT 0 CHECK (loyalty_points >= 0)
);

CREATE TABLE tickets (
    ticket_id SERIAL PRIMARY KEY,
    session_id INT NOT NULL REFERENCES sessions(session_id) ON DELETE CASCADE,
    viewer_id INT REFERENCES viewers(viewer_id) ON DELETE SET NULL,
    row_number INT NOT NULL CHECK (row_number > 0),
    seat_number INT NOT NULL CHECK (seat_number > 0),
    ticket_type VARCHAR(20) NOT NULL CHECK (ticket_type IN ('взрослый', 'детский', 'льготный')),
    status VARCHAR(20) NOT NULL CHECK (status IN ('забронирован', 'оплачен', 'использован')),
    sales_channel VARCHAR(20) NOT NULL CHECK (sales_channel IN ('онлайн', 'касса')),
    final_price NUMERIC(10, 2) NOT NULL CHECK (final_price >= 0),
    points_spent INT NOT NULL DEFAULT 0 CHECK (points_spent >= 0),
    purchase_time TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (session_id, row_number, seat_number)
);

CREATE TABLE reviews (
    review_id SERIAL PRIMARY KEY,
    movie_id INT NOT NULL REFERENCES movies(movie_id) ON DELETE CASCADE,
    viewer_id INT NOT NULL REFERENCES viewers(viewer_id) ON DELETE CASCADE,
    rating INT NOT NULL CHECK (rating BETWEEN 1 AND 10),
    comment TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (movie_id, viewer_id)
);

CREATE TABLE concession_products (
    product_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL,
    price NUMERIC(10, 2) NOT NULL CHECK (price >= 0)
);

CREATE TABLE concession_orders (
    order_id SERIAL PRIMARY KEY,
    viewer_id INT REFERENCES viewers(viewer_id) ON DELETE SET NULL,
    order_time TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    total_amount NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (total_amount >= 0)
);

CREATE TABLE concession_order_items (
    order_item_id SERIAL PRIMARY KEY,
    order_id INT NOT NULL REFERENCES concession_orders(order_id) ON DELETE CASCADE,
    product_id INT NOT NULL REFERENCES concession_products(product_id) ON DELETE RESTRICT,
    quantity INT NOT NULL CHECK (quantity > 0),
    unit_price NUMERIC(10, 2) NOT NULL CHECK (unit_price >= 0)
);