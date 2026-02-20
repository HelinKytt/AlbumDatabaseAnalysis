Music Industry Database – SQL Validation & Analytics Project

This project is a relational database built in MySQL that models a simplified music industry environment.
It includes artists, record labels, albums, and genres, along with business rules and analytical queries.

Database Structure

The database consists of the following core entities:

record_labels – record label information

artists – artist profiles and contract details

albums – album metadata and release dates

genre – music genres

artist_managers – artist–manager relationships

The schema models one-to-many relationships such as:

One record label → many artists

One artist → many albums

One genre → many albums

It also handles independent artists and contract time periods.

What This Project Demonstrates
1. Data Quality Validation

The project includes checks to ensure data completeness.
For example, detecting albums with missing titles:

SELECT *
FROM albums
WHERE album_name IS NULL;

If rows are returned, data correction is required.

2. Consistency Checks

The database verifies whether the stored number of artists per record label matches the actual number of albums registered.

This is implemented using subqueries, aggregation with GROUP BY, derived tables, JOIN-based comparisons.
These queries simulate real-world data auditing.

3. Contract Validity Logic

The project ensures albums were released within the valid contract period of an artist.

release_date BETWEEN contract_start AND contract_end

It identifies invalid releases and counts mismatches.
This models real business rule validation directly inside SQL.

4. Analytical SQL Queries

The repository includes analytical use cases such as: counting albums per record label, filtering artists by genre and time period, ranking artists by chart performance, identifying artists with single vs multiple genres,
finding the most recent independent artists.

5. Advanced Database Objects

Trigger prevents underage artists from being inserted as professional artists.

Stored Function calculates the average number of Top 100 weeks for artists born within a given year range.

View identifies artists who have released albums in multiple genres.
