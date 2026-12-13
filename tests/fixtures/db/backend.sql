-- the user's own schema (pg_dump --schema-only --no-owner --no-privileges of database app in
-- the user's backend-db-1, 2026-12-13): schemas public (beside schema.sql's tables) and foo.
-- The queries of app/ are written on it. Kept as dumped, without pg_dump's session settings
-- (transaction_timeout exists from PostgreSQL 17 only) and its \restrict lines (psql's).
DROP SCHEMA IF EXISTS foo CASCADE;
--
-- PostgreSQL database dump
--


-- Dumped from database version 18.1 (Debian 18.1-1.pgdg13+2)
-- Dumped by pg_dump version 18.1 (Debian 18.1-1.pgdg13+2)


--
-- Name: foo; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA foo;


--
-- Name: 2fa_kind; Type: TYPE; Schema: foo; Owner: -
--

CREATE TYPE foo."2fa_kind" AS ENUM (
    'a'
);


--
-- Name: _; Type: TYPE; Schema: foo; Owner: -
--

CREATE TYPE foo._ AS ENUM (
    'a'
);


--
-- Name: false; Type: DOMAIN; Schema: foo; Owner: -
--

CREATE DOMAIN foo."false" AS text;


--
-- Name: grade; Type: TYPE; Schema: foo; Owner: -
--

CREATE TYPE foo.grade AS ENUM (
    '1st',
    'my value',
    'a',
    'A',
    '_x_',
    '__x',
    'it''s',
    'back\slash',
    '',
    'none',
    'terminée'
);


--
-- Name: my domain; Type: DOMAIN; Schema: foo; Owner: -
--

CREATE DOMAIN foo."my domain" AS text;


--
-- Name: my-enum; Type: TYPE; Schema: foo; Owner: -
--

CREATE TYPE foo."my-enum" AS ENUM (
    'a'
);


--
-- Name: none; Type: TYPE; Schema: foo; Owner: -
--

CREATE TYPE foo."none" AS ENUM (
    'a'
);


--
-- Name: point2d; Type: TYPE; Schema: foo; Owner: -
--

CREATE TYPE foo.point2d AS (
	x double precision,
	y double precision,
	label text
);


--
-- Name: board; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.board AS ENUM (
    'wood',
    'blue',
    'blue2',
    'brown'
);


--
-- Name: piece_position; Type: TYPE; Schema: foo; Owner: -
--

CREATE TYPE foo.piece_position AS (
	pos foo.point2d,
	board public.board,
	placed_at timestamp with time zone
);


--
-- Name: str_enum; Type: TYPE; Schema: foo; Owner: -
--

CREATE TYPE foo.str_enum AS ENUM (
    'a'
);


--
-- Name: struct; Type: TYPE; Schema: foo; Owner: -
--

CREATE TYPE foo.struct AS (
	a integer
);


--
-- Name: true; Type: TYPE; Schema: foo; Owner: -
--

CREATE TYPE foo."true" AS (
	a integer
);


--
-- Name: address_c; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.address_c AS (
	street text,
	city text,
	zip_code integer
);


--
-- Name: challengestatus; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.challengestatus AS ENUM (
    'created',
    'canceled',
    'declined',
    'accepted'
);


--
-- Name: chesscolor; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.chesscolor AS ENUM (
    'w',
    'b'
);


--
-- Name: chesscolorchoice; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.chesscolorchoice AS ENUM (
    'rand',
    'w',
    'b'
);


--
-- Name: email; Type: DOMAIN; Schema: public; Owner: -
--

CREATE DOMAIN public.email AS text;


--
-- Name: email_address; Type: DOMAIN; Schema: public; Owner: -
--

CREATE DOMAIN public.email_address AS text
	CONSTRAINT email_address_check CHECK ((VALUE ~ '^[^@]+@[^@]+\.[^@]+$'::text));


--
-- Name: empty_t; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.empty_t AS (
);


--
-- Name: friendshipstatus; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.friendshipstatus AS ENUM (
    'pending',
    'accepted',
    'blocked'
);


--
-- Name: gamestatus; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.gamestatus AS ENUM (
    'created',
    'started',
    'aborted',
    'mate',
    'resign',
    'stalemate',
    'timeout',
    'draw',
    'nostart'
);


--
-- Name: int4range_custom; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.int4range_custom AS RANGE (
    subtype = integer,
    multirange_type_name = public.int4multirange_custom
);


--
-- Name: int_array; Type: DOMAIN; Schema: public; Owner: -
--

CREATE DOMAIN public.int_array AS integer[]
	CONSTRAINT int_array_check CHECK ((array_length(VALUE, 1) <= 10));


--
-- Name: pair; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.pair AS (
	x integer,
	y integer
);


--
-- Name: pieceset; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.pieceset AS ENUM (
    'base',
    'wiki'
);


--
-- Name: positionss; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.positionss AS (
	name text,
	boards public.chesscolor[]
);


--
-- Name: timetz_array; Type: DOMAIN; Schema: public; Owner: -
--

CREATE DOMAIN public.timetz_array AS time with time zone[];


--
-- Name: vector3; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.vector3 AS (
	x double precision,
	y double precision,
	z double precision
);




--
-- Name: worst; Type: TABLE; Schema: foo; Owner: -
--

CREATE TABLE foo.worst (
    id integer NOT NULL,
    class text,
    "None" text,
    "first name" text,
    "2fa" text,
    __secret text,
    type text,
    match text,
    _ text,
    g foo.grade,
    t foo."true",
    d foo."false"
);


--
-- Name: worst-table; Type: TABLE; Schema: foo; Owner: -
--

CREATE TABLE foo."worst-table" (
    id integer NOT NULL,
    label text
);


--
-- Name: alembic_version; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.alembic_version (
    version_num character varying(32) NOT NULL
);


--
-- Name: challenge; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.challenge (
    id integer NOT NULL,
    challenge_id character varying(8) NOT NULL,
    sender_id uuid,
    receiver_id uuid,
    status public.challengestatus NOT NULL,
    color_choice public.chesscolorchoice NOT NULL,
    color public.chesscolor NOT NULL,
    initial_fen character varying(100) NOT NULL,
    pub_date timestamp with time zone DEFAULT now() NOT NULL,
    expire_at timestamp with time zone DEFAULT (CURRENT_TIMESTAMP + '7 days'::interval) NOT NULL,
    time_control character varying(10),
    CONSTRAINT "ck_challenge_`challenge_no_self_challenge`" CHECK ((sender_id <> receiver_id)),
    CONSTRAINT "ck_challenge_`challenge_sender_required_for_receiver`" CHECK (((sender_id IS NOT NULL) OR (receiver_id IS NULL)))
);


--
-- Name: challenge_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.challenge_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: challenge_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.challenge_id_seq OWNED BY public.challenge.id;


--
-- Name: comp_test; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.comp_test (
    id integer,
    p public.pair
);


--
-- Name: friendship; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.friendship (
    id integer NOT NULL,
    sender_id uuid NOT NULL,
    receiver_id uuid NOT NULL,
    status public.friendshipstatus NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "ck_friendship_`ck_user_not_friend_with_self`" CHECK ((sender_id <> receiver_id))
);


--
-- Name: friendship_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.friendship_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: friendship_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.friendship_id_seq OWNED BY public.friendship.id;


--
-- Name: game; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.game (
    id integer NOT NULL,
    game_id character varying(8) NOT NULL,
    white_id uuid,
    black_id uuid,
    status public.gamestatus DEFAULT 'created'::public.gamestatus NOT NULL,
    pub_date timestamp with time zone DEFAULT now() NOT NULL,
    meta json DEFAULT '{}'::json NOT NULL,
    moves character varying,
    clock character varying
);


--
-- Name: game_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.game_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: game_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.game_id_seq OWNED BY public.game.id;


--
-- Name: my_first_table; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.my_first_table (
    first_column text,
    second_column integer
);


--
-- Name: notification; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notification (
    id integer NOT NULL,
    type character varying(50) NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    friendship_id integer,
    read boolean DEFAULT false NOT NULL,
    sender_id uuid NOT NULL,
    receiver_id uuid NOT NULL
);


--
-- Name: notification_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.notification_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: notification_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.notification_id_seq OWNED BY public.notification.id;


--
-- Name: test2; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.test2 (
    a public.email,
    b xml
);


--
-- Name: test3; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.test3 (
    a public.email[],
    b xml
);


--
-- Name: user_account; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_account (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    username character varying(16) NOT NULL,
    email character varying(255) NOT NULL,
    hashed_password bytea NOT NULL,
    is_staff boolean DEFAULT false NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    joined_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: user_base; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.user_base AS
 SELECT id,
    username
   FROM public.user_account ua;


--
-- Name: user_preference; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_preference (
    id integer NOT NULL,
    board public.board NOT NULL,
    pieceset public.pieceset NOT NULL,
    user_id uuid NOT NULL
);


--
-- Name: user_preference_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.user_preference_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: user_preference_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.user_preference_id_seq OWNED BY public.user_preference.id;


--
-- Name: challenge id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.challenge ALTER COLUMN id SET DEFAULT nextval('public.challenge_id_seq'::regclass);


--
-- Name: friendship id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.friendship ALTER COLUMN id SET DEFAULT nextval('public.friendship_id_seq'::regclass);


--
-- Name: game id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.game ALTER COLUMN id SET DEFAULT nextval('public.game_id_seq'::regclass);


--
-- Name: notification id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification ALTER COLUMN id SET DEFAULT nextval('public.notification_id_seq'::regclass);


--
-- Name: user_preference id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_preference ALTER COLUMN id SET DEFAULT nextval('public.user_preference_id_seq'::regclass);


--
-- Name: worst-table worst-table_pkey; Type: CONSTRAINT; Schema: foo; Owner: -
--

ALTER TABLE ONLY foo."worst-table"
    ADD CONSTRAINT "worst-table_pkey" PRIMARY KEY (id);


--
-- Name: worst worst_pkey; Type: CONSTRAINT; Schema: foo; Owner: -
--

ALTER TABLE ONLY foo.worst
    ADD CONSTRAINT worst_pkey PRIMARY KEY (id);


--
-- Name: alembic_version alembic_version_pkc; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.alembic_version
    ADD CONSTRAINT alembic_version_pkc PRIMARY KEY (version_num);


--
-- Name: challenge pk_challenge; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.challenge
    ADD CONSTRAINT pk_challenge PRIMARY KEY (id);


--
-- Name: friendship pk_friendship; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.friendship
    ADD CONSTRAINT pk_friendship PRIMARY KEY (id);


--
-- Name: game pk_game; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.game
    ADD CONSTRAINT pk_game PRIMARY KEY (id);


--
-- Name: notification pk_notification; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification
    ADD CONSTRAINT pk_notification PRIMARY KEY (id);


--
-- Name: user_account pk_user_account; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_account
    ADD CONSTRAINT pk_user_account PRIMARY KEY (id);


--
-- Name: user_preference pk_user_preference; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_preference
    ADD CONSTRAINT pk_user_preference PRIMARY KEY (id);


--
-- Name: user_account uq_user_account_email; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_account
    ADD CONSTRAINT uq_user_account_email UNIQUE (email);


--
-- Name: user_account uq_user_account_username; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_account
    ADD CONSTRAINT uq_user_account_username UNIQUE (username);


--
-- Name: user_preference uq_user_preference_user_id; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_preference
    ADD CONSTRAINT uq_user_preference_user_id UNIQUE (user_id);


--
-- Name: ix_challenge_challenge_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX ix_challenge_challenge_id ON public.challenge USING btree (challenge_id);


--
-- Name: ix_challenge_expire_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_challenge_expire_at ON public.challenge USING btree (expire_at);


--
-- Name: ix_challenge_receiver_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_challenge_receiver_id ON public.challenge USING btree (receiver_id);


--
-- Name: ix_challenge_sender_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_challenge_sender_id ON public.challenge USING btree (sender_id);


--
-- Name: ix_game_black_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_game_black_id ON public.game USING btree (black_id);


--
-- Name: ix_game_game_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX ix_game_game_id ON public.game USING btree (game_id);


--
-- Name: ix_game_white_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_game_white_id ON public.game USING btree (white_id);


--
-- Name: ix_unique_friendship; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX ix_unique_friendship ON public.friendship USING btree (LEAST(sender_id, receiver_id), GREATEST(sender_id, receiver_id));


--
-- Name: challenge fk_challenge_receiver_id_user_account; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.challenge
    ADD CONSTRAINT fk_challenge_receiver_id_user_account FOREIGN KEY (receiver_id) REFERENCES public.user_account(id) ON DELETE SET NULL;


--
-- Name: challenge fk_challenge_sender_id_user_account; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.challenge
    ADD CONSTRAINT fk_challenge_sender_id_user_account FOREIGN KEY (sender_id) REFERENCES public.user_account(id) ON DELETE SET NULL;


--
-- Name: friendship fk_friendship_receiver_id_user_account; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.friendship
    ADD CONSTRAINT fk_friendship_receiver_id_user_account FOREIGN KEY (receiver_id) REFERENCES public.user_account(id) ON DELETE CASCADE;


--
-- Name: friendship fk_friendship_sender_id_user_account; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.friendship
    ADD CONSTRAINT fk_friendship_sender_id_user_account FOREIGN KEY (sender_id) REFERENCES public.user_account(id) ON DELETE CASCADE;


--
-- Name: game fk_game_black_id_user_account; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.game
    ADD CONSTRAINT fk_game_black_id_user_account FOREIGN KEY (black_id) REFERENCES public.user_account(id) ON DELETE SET NULL;


--
-- Name: game fk_game_white_id_user_account; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.game
    ADD CONSTRAINT fk_game_white_id_user_account FOREIGN KEY (white_id) REFERENCES public.user_account(id) ON DELETE SET NULL;


--
-- Name: notification fk_notification_friendship_id_friendship; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification
    ADD CONSTRAINT fk_notification_friendship_id_friendship FOREIGN KEY (friendship_id) REFERENCES public.friendship(id) ON DELETE CASCADE;


--
-- Name: notification fk_notification_receiver_id_user_account; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification
    ADD CONSTRAINT fk_notification_receiver_id_user_account FOREIGN KEY (receiver_id) REFERENCES public.user_account(id) ON DELETE CASCADE;


--
-- Name: notification fk_notification_sender_id_user_account; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification
    ADD CONSTRAINT fk_notification_sender_id_user_account FOREIGN KEY (sender_id) REFERENCES public.user_account(id) ON DELETE CASCADE;


--
-- Name: user_preference fk_user_preference_user_id_user_account; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_preference
    ADD CONSTRAINT fk_user_preference_user_id_user_account FOREIGN KEY (user_id) REFERENCES public.user_account(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--


