/* Expected:
   - Returns 0 rows if album_name completeness is perfect
   - Returns rows to be fixed otherwise
*/
SELECT *
FROM albums
WHERE album_name IS NULL;

/*
   Count how many albums have a NULL album_name.
   Alternative to COUNT(*) - COUNT(album_name).
*/
SELECT
    SUM(
        CASE
            WHEN album_name IS NULL THEN 1
            ELSE 0
        END
    ) AS count_nulls
FROM albums;

/* ============================================================
   RECORD LABEL CONSISTENCY CHECK
   Compare expected number of artists (record_labels table)
   with actual number of albums registered (albums table)
   ============================================================ */

/*
   Compare expected vs actual count for a specific record_label_id (1).
   Uses scalar subqueries to perform comparison.
*/
SELECT
    CASE
        WHEN (
            SELECT COUNT(record_label_id)
            FROM albums
            WHERE record_label_id = 1
        ) = (
            SELECT total_no_artists
            FROM record_labels
            WHERE record_label_id = 1
        )
        THEN 'equal'
        ELSE 'not equal'
    END AS result;

 /*
   Retrieve record labels where the expected number of artists
   equals the actual number of albums registered.
*/
    SELECT
    rl.record_label_id
FROM record_labels rl
JOIN (
/* Subquery: calculate actual albums per record label */
    SELECT
        record_label_id,
        COUNT(*) AS albums_count
    FROM albums
    GROUP BY record_label_id
) a
    ON rl.record_label_id = a.record_label_id
WHERE
    rl.total_no_artists = a.albums_count;

/*
   Display number of albums per record label (excluding NULLs).
*/
SELECT 
    record_label_id, COUNT(record_label_id)
FROM
    albums
WHERE
    record_label_id IS NOT NULL
GROUP BY record_label_id
ORDER BY record_label_id;

/*
   Display expected number of artists per record label.
*/
SELECT 
    record_label_id, total_no_artists
FROM
    record_labels
WHERE
    record_label_id IS NOT NULL
GROUP BY record_label_id
ORDER BY record_label_id;

/*
   Compare actual album counts with expected artist counts
   for every record label using subqueries.
*/
SELECT
    sa.record_label_id,
    sa.albums_no_artists,
    srl.total_no_artists,
    CASE
        WHEN sa.albums_no_artists = srl.total_no_artists
            THEN 'equal'
        ELSE 'not equal'
    END AS coincidence
FROM
    (
    /* Calculate actual album count per label */
        SELECT
            record_label_id,
            COUNT(record_label_id) AS albums_no_artists
        FROM albums
        GROUP BY record_label_id
    ) sa
JOIN
    (
    /* Retrieve expected number of artists per label */
        SELECT
            record_label_id,
            total_no_artists
        FROM record_labels
    ) srl
ON sa.record_label_id = srl.record_label_id;

/*
   Count how many record labels have matching expected and actual values.
*/
SELECT
    SUM(
        CASE
            WHEN sa.albums_no_artists = srl.total_no_artists THEN 1
            ELSE 0
        END
    ) AS total_number_of_coincidences
FROM
    (
        SELECT
            record_label_id,
            COUNT(record_label_id) AS albums_no_artists
        FROM albums
        WHERE record_label_id IS NOT NULL
        GROUP BY record_label_id
    ) sa
JOIN
    (
        SELECT
            record_label_id,
            total_no_artists
        FROM record_labels
    ) srl
ON sa.record_label_id = srl.record_label_id;

/* ============================================================
   CONTRACT VALIDITY CHECK
   Ensure albums were released within contract period
   ============================================================ */

/*
   Validate whether each album release date falls
   within the artist's contract period.
*/
SELECT
    art.*,
    CASE
        WHEN alb.release_date
             BETWEEN art.record_label_contract_start_date
             AND art.record_label_contract_end_date
        THEN 'Valid'
        ELSE 'Invalid'
    END AS validity
FROM artists art
JOIN albums alb
    ON art.artist_id = alb.artist_id
WHERE
    art.record_label_contract_start_date IS NOT NULL
    AND art.record_label_contract_end_date IS NOT NULL;
 
/*
   Count albums released outside contract period.
*/
SELECT
    SUM(
        CASE
            WHEN alb.release_date
                 BETWEEN art.record_label_contract_start_date
                 AND art.record_label_contract_end_date
            THEN 0
            ELSE 1
        END
    ) AS number_of_mismatches
FROM artists art
JOIN albums alb
    ON art.artist_id = alb.artist_id
WHERE
-- Consider only artists with complete contract date information
    art.record_label_contract_start_date IS NOT NULL
    AND art.record_label_contract_end_date IS NOT NULL;

/* ============================================================
   GENERAL AGGREGATION & FILTERING QUERIES
   ============================================================ */

/*
   Count albums per record label.
*/
SELECT
    record_label_id,
    COUNT(*)
FROM albums
WHERE record_label_id IS NOT NULL
GROUP BY record_label_id
ORDER BY record_label_id;

/*
   Retrieve artists who released albums in selected genres
   within a specified time period.
*/
SELECT DISTINCT
    artist_id
FROM albums
WHERE genre_id IN ('g03', 'g07', 'g12')
  AND release_date BETWEEN '1997-01-01' AND '2004-12-31'
ORDER BY artist_id;

/*
   Retrieve artists with more than 15 Top 100 weeks
   and contract duration longer than 10 years.
*/
SELECT
    *
FROM artists
WHERE
    no_weeks_top_100 > 15
    AND TIMESTAMPDIFF(
        YEAR,
        record_label_contract_start_date,
        record_label_contract_end_date
    ) > 10;

/*
   Retrieve genres associated with a specific artist.
*/
SELECT 
    art.artist_id,
    art.artist_first_name,
    art.artist_last_name,
    g.genre_id,
    g.genre_name
FROM
    artists art
        JOIN
    albums alb ON art.artist_id = alb.artist_id
        JOIN
    genre g ON alb.genre_id = g.genre_id
WHERE
    art.artist_id = 1152
GROUP BY g.genre_id
ORDER BY art.artist_first_name , art.artist_last_name;

/* ============================================================
   INDEPENDENT ARTIST QUERY
   ============================================================ */

/*
   Retrieve independent artist(s) who most recently
   started their independent career.
*/
SELECT
    a.artist_id,
    a.artist_first_name,
    a.artist_last_name,
    aa.start_date_ind_artist
FROM
    (
     /* Find most recent independent start date */
        SELECT
            MAX(start_date_ind_artist) AS start_date_ind_artist
        FROM artists
    ) aa
JOIN artists a
 -- Match artists whose independent start date equals the latest start date
    ON a.start_date_ind_artist = aa.start_date_ind_artist
WHERE
    dependency = 'independent artist';

/* ============================================================
   TRIGGER: PREVENT UNDERAGE PROFESSIONAL ARTISTS
   ============================================================ */
DROP TRIGGER IF EXISTS trig_artist;
DELIMITER $$

CREATE TRIGGER trig_artist
BEFORE INSERT ON artists
FOR EACH ROW
BEGIN
/* If artist is younger than 18, override status */
    IF (YEAR(DATE(SYSDATE())) - YEAR(NEW.birth_date)) < 18 THEN
        SET NEW.dependency = 'Not Professional Yet',
            NEW.no_weeks_top_100 = 0;
    END IF;
END $$
DELIMITER ;

/* Test insert to validate trigger behavior */
INSERT INTO artists VALUES
(1278, 'John', 'Johnson', '2009-01-18', 4, 10,
 'signed to a record label', '2014-2-2', '2018-5-14', NULL);
 
 /* ============================================================
   UNION & RELATIONAL QUERIES
   ============================================================ */

/*
   Example UNION query combining artists based on ID ranges.
*/
SELECT
    art.artist_id,
    art.artist_first_name,
    art.artist_last_name,
    (
        SELECT artist_id
        FROM albums
        WHERE artist_id = 1012
    ) AS manager_id
FROM artists art
JOIN albums alb
    ON art.artist_id = alb.artist_id
WHERE art.artist_id < 1025
UNION
SELECT
    art.artist_id,
    art.artist_first_name,
    art.artist_last_name,
    (
        SELECT artist_id
        FROM albums
        WHERE artist_id = 1022
    ) AS manager_id
FROM artists art
JOIN albums alb
    ON art.artist_id = alb.artist_id
WHERE art.artist_id > 1250;

/*
   Self-join example: identify artist-manager relationships.
*/
SELECT
    m1.*
FROM
    artist_managers m1
        JOIN
    artist_managers m2 ON m1.artist_id = m2.manager_id
WHERE
    m2.manager_id IN (
        SELECT artist_id
        FROM artist_managers
    )
GROUP BY artist_id;

/*
   CROSS JOIN example: combine artists with record labels
   (Cartesian product filtered by condition).
*/
SELECT
    a.artist_first_name,
    a.artist_last_name,
    rl.record_label_name
FROM
    artists a
    CROSS JOIN
    record_labels rl
WHERE
    a.artist_id < 1016;

/* ============================================================
   ANALYTICAL QUERIES
   ============================================================ */

/*
   Artists with albums ranked by Top 100 weeks (descending).
*/
SELECT
    art.artist_id,
    art.artist_first_name,
    art.artist_last_name,
    art.no_weeks_top_100
FROM artists art
WHERE art.artist_id IN (
    SELECT alb.artist_id
    FROM albums alb
)
ORDER BY art.no_weeks_top_100 DESC;

/*
   Same ranking logic using JOIN instead of subquery.
*/
SELECT
    art.artist_id,
    art.artist_first_name,
    art.artist_last_name,
    art.no_weeks_top_100
FROM artists art
JOIN albums alb
    ON art.artist_id = alb.artist_id
GROUP BY art.artist_id
ORDER BY art.no_weeks_top_100 DESC;

/* ============================================================
   FUNCTION: Average Top 100 Weeks by Birth Year Range
   ============================================================ */

DROP FUNCTION IF EXISTS f_avg_no_weeks_100;
DELIMITER $$
CREATE FUNCTION f_avg_no_weeks_100 (
    p_start_year INTEGER,
    p_end_year INTEGER
)
RETURNS DECIMAL(10,4)
DETERMINISTIC
BEGIN

    DECLARE v_avg_no_weeks_100 DECIMAL(10,4);
/* Calculate average Top 100 weeks for artists in given birth range */
    SELECT
        AVG(no_weeks_top_100)
    INTO v_avg_no_weeks_100
    FROM artists
    WHERE YEAR(birth_date) BETWEEN p_start_year AND p_end_year;

    RETURN v_avg_no_weeks_100;

END$$
DELIMITER ;

/* ============================================================
   GENRE ANALYSIS
   ============================================================ */

/*
   Retrieve artists who released albums in only one genre.
*/
SELECT
    a.artist_id,
    a.artist_first_name,
    a.artist_last_name
FROM
    artists a
JOIN
    albums al ON a.artist_id = al.artist_id
GROUP BY
    a.artist_id, a.artist_first_name, a.artist_last_name
HAVING
    COUNT(DISTINCT al.genre_id) = 1;
 
/*
   View: Artists who released albums in multiple genres.
*/
CREATE OR REPLACE VIEW albums_multiple_genres AS
SELECT
    art.artist_id,
    COUNT(DISTINCT alb.genre_id) AS no_of_genres
FROM albums alb
JOIN artists art
    ON alb.artist_id = art.artist_id
GROUP BY art.artist_id
HAVING no_of_genres > 1;


