-- Real analytics queries, from three projects, adapted: their tables and columns replaced by this
-- database's, their structure kept. `-- source:` is the project and the file of the original:
--   devstats   https://github.com/cncf/devstats (the CNCF projects' activity on GitHub), commit
--              9d4e758b8, folder metrics/shared. Apache License 2.0
--   mimic-code https://github.com/MIT-LCP/mimic-code (the MIMIC medical database's concepts), commit
--              ce13daa43, folder mimic-iv/concepts_postgres. MIT License, Copyright (c) 2019 MIT
--              Laboratory for Computational Physiology
--   umami      https://github.com/umami-software/umami (web analytics), commit 71b7be542, folder
--              src/queries/sql. MIT License, Copyright (c) 2022 Umami Software, Inc.

-- name: comments_per_post :one
-- source: devstats pr_comments.sql
-- expect: NN ⊤ ⊤ ⊤
with post_comments as (
    select c.post_id as post,
        count(distinct c.id) as cnt
    from
        comments c,
        posts p
    where
        c.post_id = p.id
        and c.author_id is not null
        and p.published_at >= :start
        and p.published_at < :stop
        and (lower(p.title) not like all(array['%[bot]', 'bot-%']))
    group by
        c.post_id
)
select
    'post_comms_med,post_comms_p85,post_comms_p95' as name,
    percentile_disc(0.5) within group (order by cnt asc) as median,
    percentile_disc(0.85) within group (order by cnt asc) as percentile_85,
    percentile_disc(0.95) within group (order by cnt asc) as percentile_95
from
    post_comments;

-- name: new_authors :many
-- source: devstats new_contributors.sql
-- expect: NN ⊤ ⊤
-- note: a NULL :n makes the divisions NULL
with prev as (
    select distinct author_id
    from
        posts
    where
        published_at < :start
)
select
    'new_authors;All;authors,posts' as name,
    round(count(distinct author_id) / :n::numeric, 2) as authors,
    round(count(distinct id) / :n::numeric, 2) as posts
from
    posts
where
    published_at >= :start
    and published_at < :stop
    and author_id not in (select author_id from prev)
union select sub.name,
    round(count(distinct sub.author_id) / :n::numeric, 2) as authors,
    round(count(distinct sub.id) / :n::numeric, 2) as posts
from (
        select 'new_authors;' || u.mood || ';authors,posts' as name,
        p.author_id,
        p.id
    from
        users u,
        posts p
    where
        p.author_id = u.id
        and p.published_at >= :start
        and p.published_at < :stop
        and p.author_id not in (select author_id from prev)
    ) sub
where
    sub.name is not null
group by
    sub.name
order by
    posts desc,
    name asc;

-- name: time_to_ship :many
-- source: devstats time_metrics.sql
-- engine: bypass
-- expect: NN NN NN
-- note: the CASE's ELSE is reached for a coupon that is not NULL (the HAVING), greatest(NULL, 0) is 0
with latest as (
    select distinct on (o.id)
        o.created_at,
        o.shipped_at,
        o.coupon
    from
        app.orders o
    where
        o.created_at >= :start
        and o.created_at < :stop
        and o.shipped_at is not null
    order by
        o.id,
        o.created_at desc
), tdiffs as (
    select
        extract(epoch from (l.shipped_at - l.created_at)) / 3600 as open_to_ship,
        l.coupon
    from
        latest l
)
select
    case
        when grouping(coupon) = 1 then 'tmet;All;med,p85'
        else 'tmet;' || coupon || ';med,p85'
    end as name,
    greatest(percentile_disc(0.5) within group (order by open_to_ship asc), 0) as m_o2s,
    greatest(percentile_disc(0.85) within group (order by open_to_ship asc), 0) as pc_o2s
from
    tdiffs
group by
    grouping sets ((coupon), ())
having
    grouping(coupon) = 1
    or coupon is not null
order by
    name asc;

-- name: orders_age :many
-- source: devstats issues_age.sql
-- expect: NN NN ⊤
-- note: the first arm is a plain aggregate: its median is NULL without an order
with tdiffs as (
    select
        o.id,
        o.coupon,
        extract(epoch from o.shipped_at - o.created_at) / 3600.0 as age
    from
        app.orders o
    where
        o.shipped_at is not null
        and o.created_at >= :start
        and o.created_at < :stop
)
select
    'oage;All;n,m' as name,
    round(count(distinct t.id) / 2.0, 2) as num,
    percentile_disc(0.5) within group (order by t.age asc) as age_median
from
    tdiffs t
union
select
    'oage;' || t.coupon || ';n,m' as name,
    round(count(distinct t.id) / 2.0, 2) as num,
    percentile_disc(0.5) within group (order by t.age asc) as age_median
from
    tdiffs t
where
    t.coupon is not null
group by
    t.coupon;

-- name: user_activity :many
-- source: devstats user_activity.sql
-- expect: NN NN NN NN NN
select
    concat('user;', sub.cuser, '`', sub.repo_group, ';activity,pushes,comments,contributions'),
    round(sub.activity / 7.0, 2) as activity,
    round(sub.pushes / 7.0, 2) as pushes,
    round((sub.review_comments + sub.issue_comments) / 7.0, 2) as comments,
    round(sub.contributions / 7.0, 2) as contributions
from (
    select user_id as cuser,
        'all' as repo_group,
        count(id) as activity,
        count(id) filter(where kind = 'PushEvent') as pushes,
        count(id) filter(where kind = 'PullRequestReviewCommentEvent') as review_comments,
        count(id) filter(where kind = 'IssueCommentEvent') as issue_comments,
        count(id) filter(where kind in ('IssuesEvent', 'PullRequestEvent', 'PushEvent')) as contributions
    from
        app.events
    where
        happened_at >= :start
        and happened_at < :stop
        and (lower(kind) not like all(array['%[bot]', 'bot-%']))
        and user_id in (select id from app.users)
    group by
        user_id
    union select ev.user_id as cuser,
        ev.state::text as repo_group,
        count(distinct ev.id) as activity,
        count(distinct ev.id) filter(where ev.kind = 'PushEvent') as pushes,
        count(distinct ev.id) filter(where ev.kind = 'PullRequestReviewCommentEvent') as review_comments,
        count(distinct ev.id) filter(where ev.kind = 'IssueCommentEvent') as issue_comments,
        count(distinct ev.id) filter(where ev.kind in ('IssuesEvent', 'PullRequestEvent', 'PushEvent')) as contributions
    from
        app.users r,
        app.events ev
    where
        r.id = ev.user_id
        and ev.happened_at >= :start
        and ev.happened_at < :stop
    group by
        ev.user_id,
        ev.state
) sub
order by
    activity desc;

-- name: roles_of_challenges :many
-- source: devstats bus_factor.sql
-- expect: NN NN ⊤ ⊤
-- witness: INSERT INTO user_account (id, username, email, hashed_password) VALUES ('00000000-0000-0000-0000-000000000001', 'a', 'a', ''); INSERT INTO challenge (challenge_id, sender_id, status, color_choice, color, initial_fen) VALUES ('a', '00000000-0000-0000-0000-000000000001', 'declined', 'b', 'w', 'a')
-- witness_params: '2024-01-01', '2099-01-01'
select
    c.challenge_id,
    v.role,
    v.actor_id,
    lower(v.actor_name) as actor_name
from
    challenge c
left join
    user_account s
on
    s.id = c.sender_id
left join
    user_account r
on
    r.id = c.receiver_id
cross join lateral (
    values
        ('sender', c.sender_id, s.username),
        ('receiver', c.receiver_id, r.username)
) as v(role, actor_id, actor_name)
where
    c.pub_date >= :start
    and c.pub_date < :stop;

-- name: first_and_last_events :many
-- source: mimic-code demographics/icustay_times.sql
-- expect: NN ⊤ ⊤ ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a'); INSERT INTO app.events (user_id, kind, happened_at) VALUES (1, 'login', '2024-01-01')
WITH t1 AS (
    SELECT
        e.user_id,
        MIN(happened_at) AS first_at,
        MAX(happened_at) AS last_at
    FROM app.events AS e
    /* only look at logins */
    WHERE
        e.kind = 'login'
    GROUP BY
        e.user_id
)
SELECT
    u.id,
    u.name,
    t1.first_at,
    t1.last_at
FROM app.users AS u
LEFT JOIN t1
    ON u.id = t1.user_id;

-- name: order_detail :many
-- source: mimic-code demographics/icustay_detail.sql
-- expect: NN ⊤ NN ⊤ ⊤ NN NN ⊤ NN NN
SELECT
    o.id,
    u.name,
    o.created_at,
    o.shipped_at,
    (CAST(o.shipped_at AS DATE) - CAST(o.created_at AS DATE)) AS days_to_ship,
    DENSE_RANK() OVER (PARTITION BY o.user_id ORDER BY o.created_at NULLS FIRST) AS order_seq,
    CASE
        WHEN DENSE_RANK() OVER (PARTITION BY o.user_id ORDER BY o.created_at NULLS FIRST) = 1
        THEN TRUE
        ELSE FALSE
    END AS first_order,
    ROUND(
        CAST(CAST(CAST(EXTRACT(EPOCH FROM DATE_TRUNC('hour', o.shipped_at) - DATE_TRUNC('hour', o.created_at)) / 3600 AS BIGINT) AS DOUBLE PRECISION) / 24.0 AS DECIMAL(38, 9)),
        2
    ) AS days_exact,
    DENSE_RANK() OVER (PARTITION BY o.status ORDER BY o.created_at NULLS FIRST) AS status_seq,
    u.email
FROM app.orders AS o
INNER JOIN app.users AS u
    ON o.user_id = u.id;

-- name: payments_after_orders :many
-- source: mimic-code sepsis/suspicion_of_infection.sql
-- expect: NN NN NN ⊤ ⊤ NN
WITH ord AS (
    SELECT
        o.user_id,
        o.id AS order_id,
        DATE_TRUNC('day', o.placed_at) AS order_date,
        ROW_NUMBER() OVER (
            PARTITION BY user_id
            ORDER BY placed_at NULLS FIRST, shipped_at NULLS FIRST, id NULLS FIRST
        ) AS order_seq
    FROM store.orders AS o
), pay AS (
    SELECT
        order_id,
        /* these aggregates collapse the duplicates down to 1 row */
        MAX(paid_at) AS paid_at,
        CAST(MAX(paid_at) AS DATE) AS paid_date,
        MAX(
            CASE
                WHEN NOT failure_reason IS NULL
                AND failure_reason <> ''
                AND failure_reason <> 'CANCELLED'
                THEN 1
                ELSE 0
            END
        ) AS failed
    FROM store.payments
    GROUP BY
        order_id
)
SELECT
    ord.user_id,
    ord.order_id,
    ord.order_seq,
    COALESCE(pay.paid_at, CAST(pay.paid_date AS TIMESTAMP)) AS last_paid_at,
    pay.failed,
    ROW_NUMBER() OVER (
        PARTITION BY ord.user_id, ord.order_seq
        ORDER BY pay.paid_date NULLS FIRST, pay.paid_at, pay.failed DESC NULLS LAST
    ) AS pay_seq
FROM ord
/* paid after the order, but no more than 72 hours after */
LEFT JOIN pay
    ON ord.order_id = pay.order_id
    AND (
        (
            NOT pay.paid_at IS NULL
            AND pay.paid_at > ord.order_date
            AND pay.paid_at <= ord.order_date + INTERVAL '72' HOUR
        )
        OR (
            pay.paid_at IS NULL
            AND pay.failed = 1
        )
    );

-- name: risk_stages :many
-- source: mimic-code organfailure/kdigo_stages.sql
-- expect: NN ⊤ ⊤ NN ⊤ ⊤ ⊤ NN
WITH rating_stg AS (
    SELECT
        r.product_id,
        r.created_at AS charted_at,
        CASE
            WHEN r.rating >= (4 * 3.0) THEN 3
            WHEN r.rating >= 4 AND (r.rating >= 3 + 0.3 OR r.rating >= (1.5 * 3)) THEN 3
            WHEN r.rating >= 2 THEN 2
            ELSE 0
        END AS stage_rating
    FROM app.reviews AS r
), stock_stg /* stages for the stock */ AS (
    SELECT
        i.product_id,
        o.created_at AS charted_at,
        CASE
            WHEN p.stock IS NULL
            THEN NULL
            WHEN o.created_at <= p.discontinued_at + INTERVAL '6' HOUR
            THEN 0
            WHEN p.stock >= 24 AND i.qty < 3
            THEN 3
            WHEN p.stock >= 6 AND i.qty < 5
            THEN 1
            ELSE 0
        END AS stage_stock
    FROM app.order_items AS i
    INNER JOIN app.products AS p
        ON i.product_id = p.id
    INNER JOIN app.orders AS o
        ON o.id = i.order_id
), note_stg AS (
    SELECT
        product_id,
        CASE WHEN NOT note IS NULL THEN 3 ELSE NULL END AS stage_note
    FROM app.order_items
    WHERE
        NOT note IS NULL
), tm_stg /* get all the times documented */ AS (
    SELECT
        product_id,
        charted_at
    FROM rating_stg
    UNION
    SELECT
        product_id,
        charted_at
    FROM stock_stg
)
SELECT
    p.id,
    p.price,
    p.stock,
    tm.charted_at,
    r.stage_rating,
    s.stage_stock,
    n.stage_note,
    GREATEST(
        COALESCE(r.stage_rating, 0),
        COALESCE(s.stage_stock, 0),
        COALESCE(n.stage_note, 0)
    ) AS stage
FROM app.products AS p
INNER JOIN tm_stg AS tm
    ON p.id = tm.product_id
LEFT JOIN rating_stg AS r
    ON p.id = r.product_id AND tm.charted_at = r.charted_at
LEFT JOIN stock_stg AS s
    ON p.id = s.product_id AND tm.charted_at = s.charted_at
LEFT JOIN note_stg AS n
    ON p.id = n.product_id;

-- name: measures_by_user :many
-- source: mimic-code measurement/vitalsign.sql
-- expect: ⊤ NN ⊤ ⊤ ⊤
-- witness: INSERT INTO app.events (kind, happened_at, score) VALUES ('pulse', '2024-01-01', 1)
-- witness: INSERT INTO app.events (kind, happened_at, score) VALUES ('pressure', '2024-01-01', 1)
-- witness: INSERT INTO app.events (kind, happened_at, score) VALUES ('temp_c', '2024-01-01', 32.00)
SELECT
    e.user_id,
    e.happened_at,
    AVG(CASE WHEN e.kind IN ('pulse') AND e.score > 0 AND e.score < 300 THEN e.score END) AS heart_rate,
    AVG(CASE WHEN e.kind IN ('pressure', 'pressure_art') AND e.score > 0 AND e.score < 400 THEN e.score END) AS sbp,
    ROUND(
        CAST(AVG(
            CASE
                WHEN e.kind IN ('temp_f') AND e.score > 70 AND e.score < 120
                THEN (e.score - 32) / 1.8
                WHEN e.kind IN ('temp_c') AND e.score > 10 AND e.score < 50
                THEN e.score
            END
        ) AS DECIMAL),
        2
    ) AS temperature
FROM app.events AS e
WHERE
    NOT e.user_id IS NULL OR e.kind IN ('pulse', 'pressure', 'pressure_art', 'temp_f', 'temp_c')
GROUP BY
    e.user_id,
    e.happened_at;

-- name: event_durations :many
-- source: mimic-code treatment/ventilation.sql
-- expect: ⊤ NN NN NN NN
-- witness: INSERT INTO app.events (kind, happened_at) VALUES ('2024-01-01', now()), ('2024-01-01', now() - interval '1 hour')
-- witness: INSERT INTO app.events (user_id, kind, happened_at) VALUES (1, 'a', now()), (1, 'a', now() - interval '1 hour')
WITH vd0 AS (
    SELECT
        user_id,
        happened_at,
        LAG(happened_at, 1) OVER (PARTITION BY user_id, kind ORDER BY happened_at NULLS FIRST) AS happened_at_lag,
        LEAD(happened_at, 1) OVER w AS happened_at_lead,
        kind,
        LAG(kind, 1) OVER w AS kind_lag
    FROM app.events
    WHERE
        NOT kind IS NULL
    WINDOW w AS (PARTITION BY user_id ORDER BY happened_at NULLS FIRST)
), vd1 AS (
    SELECT
        user_id,
        happened_at,
        happened_at_lead,
        kind,
        /* now we determine if the current event is a new one */
        CASE
            /* if lag is null, this is the first event of the user */
            WHEN kind_lag IS NULL
            THEN 1
            /* a 14 hour gap always initiates a new event */
            WHEN happened_at_lag <= happened_at - INTERVAL '14' HOUR
            THEN 1
            /* not a new event if identical to the last row */
            WHEN kind_lag <> kind
            THEN 1
            ELSE 0
        END AS new_event
    FROM vd0
), vd2 AS (
    SELECT
        vd1.user_id,
        vd1.happened_at,
        vd1.happened_at_lead,
        vd1.kind,
        /* create a cumulative sum of the instances of new events */
        SUM(new_event) OVER (PARTITION BY user_id ORDER BY happened_at NULLS FIRST) AS seq_num
    FROM vd1
)
SELECT
    user_id,
    MIN(happened_at) AS started_at,
    /* the end time is the start of the next event, or the last time seen */
    MAX(
        CASE
            WHEN happened_at_lead IS NULL OR happened_at_lead >= happened_at + INTERVAL '14' HOUR
            THEN happened_at
            ELSE happened_at_lead
        END
    ) AS ended_at,
    MAX(kind) AS kind,
    seq_num
FROM vd2
GROUP BY
    user_id,
    seq_num
HAVING
    MIN(happened_at) <> MAX(happened_at);

-- name: comorbidities :many
-- source: mimic-code comorbidity/charlson.sql
-- expect: NN NN NN NN NN
WITH com AS (
    SELECT
        o.id,
        /* Repeat customer */
        MAX(
            CASE
                WHEN SUBSTRING(o.coupon FROM 1 FOR 3) IN ('410', '412') OR SUBSTRING(o.coupon FROM 1 FOR 4) = 'I252'
                THEN 1
                ELSE 0
            END
        ) AS repeat_coupon,
        /* Large order */
        MAX(CASE WHEN o.total > 100 OR o.status = 'large' THEN 1 ELSE 0 END) AS large_order
    FROM app.orders AS o
    GROUP BY
        o.id
), ag AS (
    SELECT
        id,
        COUNT(*) AS items,
        CASE WHEN COUNT(*) <= 40 THEN 0 WHEN COUNT(*) <= 50 THEN 1 ELSE 2 END AS items_score
    FROM app.orders
    GROUP BY
        id
)
SELECT
    o.id,
    ag.items_score,
    com.repeat_coupon,
    com.large_order,
    ag.items_score + com.repeat_coupon + GREATEST(3 * com.large_order, com.repeat_coupon) AS score
FROM app.orders AS o
LEFT JOIN com
    ON o.id = com.id
LEFT JOIN ag
    ON com.id = ag.id;

-- name: top_referrers :many
-- source: umami getAttribution.ts
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a'); INSERT INTO app.events (user_id, kind, happened_at, day_txt, amount_txt) VALUES (1, 'view', '2024-01-01', 'a.com', 'www.b.com'), (1, 'buy', '2024-01-02', NULL, NULL)
-- witness_params: '2024-01-01', '2024-02-01', 'buy'
WITH events AS (
    select distinct
        app.events.user_id,
        max(app.events.happened_at) max_dt
    from app.events
    where app.events.happened_at between :start_date and :end_date
        and app.events.kind = :step
    group by 1
), model AS (
    select e.user_id,
        max(we.happened_at) happened_at
    from events e
    join app.events we
        on we.user_id = e.user_id
    where we.happened_at between :start_date and :end_date
        and we.happened_at < e.max_dt
    group by e.user_id
)
select coalesce(we.day_txt, '') as "name",
    count(distinct we.user_id) as "value"
from model m
join app.events we
    on we.happened_at = m.happened_at
    and we.user_id = m.user_id
join app.users s
    on s.id = m.user_id
where we.happened_at between :start_date and :end_date
    and we.day_txt != regexp_replace(we.amount_txt, '^www.', '')
    and we.day_txt != ''
group by 1
order by 2 desc
limit 20;

-- name: paid_ads :many
-- source: umami getAttribution.ts
-- expect: NN NN
WITH results AS (
    select
        case
            when coalesce(coupon, '') != '' then 'Coupons'
            when coalesce(status, '') != 'pending' then 'Others'
            else ''
        end as "name",
        count(distinct o.user_id) as "value"
    from app.orders o
    where o.created_at between :start_date and :end_date
    group by 1
    order by 2 desc
    limit 20
)
SELECT *
FROM results
WHERE name != '';

-- name: breakdown :many
-- source: umami getBreakdown.ts
-- expect: NN NN NN NN ⊤
select
    sum(t.c) as "views",
    count(distinct t.user_id) as "visitors",
    sum(case when t.c = 1 then 1 else 0 end) as "bounces",
    sum(extract(epoch from (t.max_time - t.min_time))) as "totaltime",
    state
from (
    select
        state,
        app.events.user_id,
        sum(case when app.events.kind NOT IN ('2', '5') then 1 else 0 end) as "c",
        min(app.events.happened_at) as "min_time",
        max(app.events.happened_at) as "max_time"
    from app.events
    where app.events.happened_at between :start_date and :end_date
        and app.events.kind != 'performance'
    group by state, app.events.user_id
    having sum(case when app.events.kind NOT IN ('2', '5') then 1 else 0 end) > 0
) as t
group by state
order by 2 desc, 1 desc
limit 500;

-- name: event_data_values :many
-- source: umami getEventDataArraySeries.ts
-- expect: ⊤ ⊤ NN
-- witness: INSERT INTO app.users (id, email, created_at) VALUES (1, 'a', '2024-01-01'); INSERT INTO app.events (user_id, kind, happened_at, payload) VALUES (1, 'k', '2024-01-02', '{"values": ["a", null]}'), (1, 'k', 'infinity', '{"values": ["b"]}')
-- witness_params: '2024-01-01', 'infinity', 'k'
-- note: a JSON null is NULL as text; to_char of an infinite date is NULL
select
    array_item.value as x,
    to_char(date_trunc('day', app.events.happened_at at time zone 'UTC'), 'YYYY-MM-DD HH24:00:00') as t,
    count(*) as y
from app.events
join app.users on app.users.id = app.events.user_id
    and app.users.created_at between :start_date and :end_date
cross join lateral jsonb_array_elements_text(coalesce(app.events.payload -> 'values', '[]')::jsonb) as array_item(value)
where app.events.happened_at between :start_date and :end_date
    and app.events.kind = :event_name
group by 1, 2
order by 2;

-- name: event_groups :many
-- source: umami error queries (query.ts)
-- expect: NN NN NN NN NN
select
    kind as "id",
    count(*) as "occurrences",
    count(distinct user_id) as "visits",
    min(happened_at) as "firstSeen",
    max(happened_at) as "lastSeen"
from app.events
where happened_at between :start_date and :end_date
group by kind;

-- name: paged_event_data :many
-- source: umami getEventData.ts
-- expect: NN NN ⊤ ⊤ ⊤ NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a'); INSERT INTO app.events (user_id, kind, happened_at) VALUES (1, 'a', '2024-01-01')
-- witness_params: '2024-01-01', '2024-01-01', NULL, NULL
with paged_events as (
    select app.events.id
    from app.events
    join app.users on app.users.id = app.events.user_id
    where app.events.happened_at between :start_date and :end_date
    group by app.events.id
    order by max(app.events.happened_at) desc
    limit :size
    offset :skip
)
select
    app.events.id as "eventId",
    app.events.kind as "eventName",
    app.events.amount_txt as "stringValue",
    app.events.score as "numberValue",
    app.events.day_txt as "dateValue",
    app.events.happened_at as "createdAt"
from app.events
join paged_events on paged_events.id = app.events.id
where app.events.happened_at between :start_date and :end_date
order by app.events.happened_at desc;
