--
-- CREATE_INDEX
-- Create ancillary data structures (i.e. indices)
--

-- directory paths are passed to us in environment variables
\getenv abs_srcdir PG_ABS_SRCDIR

--
-- BTREE
--
CREATE INDEX onek_unique1 ON onek USING btree(unique1 int4_ops);

CREATE INDEX IF NOT EXISTS onek_unique1 ON onek USING btree(unique1 int4_ops);

CREATE INDEX IF NOT EXISTS ON onek USING btree(unique1 int4_ops);

CREATE INDEX onek_unique2 ON onek USING btree(unique2 int4_ops);

CREATE INDEX onek_hundred ON onek USING btree(hundred int4_ops);

CREATE INDEX onek_stringu1 ON onek USING btree(stringu1 name_ops);

CREATE INDEX tenk1_unique1 ON tenk1 USING btree(unique1 int4_ops);

CREATE INDEX tenk1_unique2 ON tenk1 USING btree(unique2 int4_ops);

CREATE INDEX tenk1_hundred ON tenk1 USING btree(hundred int4_ops);

CREATE INDEX tenk1_thous_tenthous ON tenk1 (thousand, tenthous);

CREATE INDEX tenk2_unique1 ON tenk2 USING btree(unique1 int4_ops);

CREATE INDEX tenk2_unique2 ON tenk2 USING btree(unique2 int4_ops);

CREATE INDEX tenk2_hundred ON tenk2 USING btree(hundred int4_ops);

CREATE INDEX rix ON road USING btree (name text_ops);

CREATE INDEX iix ON ihighway USING btree (name text_ops);

CREATE INDEX six ON shighway USING btree (name text_ops);

-- test comments
COMMENT ON INDEX six_wrong IS 'bad index';
COMMENT ON INDEX six IS 'good index';
COMMENT ON INDEX six IS NULL;
SELECT obj_description('six'::regclass, 'pg_class') IS NULL AS six_comment_is_null;
COMMENT ON INDEX six IS 'add the comment back';
COMMENT ON INDEX six IS ''; -- empty string removes the comment, same as NULL
SELECT obj_description('six'::regclass, 'pg_class') IS NULL AS six_comment_is_null;

--
-- BTREE partial indices
--
CREATE INDEX onek2_u1_prtl ON onek2 USING btree(unique1 int4_ops)
	where unique1 < 20 or unique1 > 980;

CREATE INDEX onek2_u2_prtl ON onek2 USING btree(unique2 int4_ops)
	where stringu1 < 'B';

CREATE INDEX onek2_stu1_prtl ON onek2 USING btree(stringu1 name_ops)
	where onek2.stringu1 >= 'J' and onek2.stringu1 < 'K';

--
-- GiST (rtree-equivalent opclasses only)
--

CREATE TABLE slow_emp4000 (
	home_base	 box
);

CREATE TABLE fast_emp4000 (
	home_base	 box
);

\set filename :abs_srcdir '/data/rect.data'
COPY slow_emp4000 FROM :'filename';

INSERT INTO fast_emp4000 SELECT * FROM slow_emp4000;

ANALYZE slow_emp4000;
ANALYZE fast_emp4000;

CREATE INDEX grect2ind ON fast_emp4000 USING gist (home_base);

-- we want to work with a point_tbl that includes a null
CREATE TEMP TABLE point_tbl AS SELECT * FROM public.point_tbl;
INSERT INTO POINT_TBL(f1) VALUES (NULL);

CREATE INDEX gpointind ON point_tbl USING gist (f1);

CREATE TEMP TABLE gpolygon_tbl AS
    SELECT polygon(home_base) AS f1 FROM slow_emp4000;
INSERT INTO gpolygon_tbl VALUES ( '(1000,0,0,1000)' );
INSERT INTO gpolygon_tbl VALUES ( '(0,1000,1000,1000)' );

CREATE TEMP TABLE gcircle_tbl AS
    SELECT circle(home_base) AS f1 FROM slow_emp4000;

CREATE INDEX ggpolygonind ON gpolygon_tbl USING gist (f1);

CREATE INDEX ggcircleind ON gcircle_tbl USING gist (f1);

--
-- Test GiST indexes
--

-- get non-indexed results for comparison purposes

SET enable_seqscan = ON;
SET enable_indexscan = OFF;
SET enable_bitmapscan = OFF;

SELECT * FROM fast_emp4000
    WHERE home_base <@ '(200,200),(2000,1000)'::box
    ORDER BY (home_base[0])[0];

SELECT count(*) FROM fast_emp4000 WHERE home_base && '(1000,1000,0,0)'::box;

SELECT count(*) FROM fast_emp4000 WHERE home_base IS NULL;

SELECT count(*) FROM gpolygon_tbl WHERE f1 && '(1000,1000,0,0)'::polygon;

SELECT count(*) FROM gcircle_tbl WHERE f1 && '<(500,500),500>'::circle;

SELECT count(*) FROM point_tbl WHERE f1 <@ box '(0,0,100,100)';

SELECT count(*) FROM point_tbl WHERE box '(0,0,100,100)' @> f1;

SELECT count(*) FROM point_tbl WHERE f1 <@ polygon '(0,0),(0,100),(100,100),(50,50),(100,0),(0,0)';

SELECT count(*) FROM point_tbl WHERE f1 <@ circle '<(50,50),50>';

SELECT count(*) FROM point_tbl p WHERE p.f1 << '(0.0, 0.0)';

SELECT count(*) FROM point_tbl p WHERE p.f1 >> '(0.0, 0.0)';

SELECT count(*) FROM point_tbl p WHERE p.f1 <<| '(0.0, 0.0)';

SELECT count(*) FROM point_tbl p WHERE p.f1 |>> '(0.0, 0.0)';

SELECT count(*) FROM point_tbl p WHERE p.f1 ~= '(-5, -12)';

SELECT * FROM point_tbl ORDER BY f1 <-> '0,1';

SELECT * FROM point_tbl WHERE f1 IS NULL;

SELECT * FROM point_tbl WHERE f1 IS NOT NULL ORDER BY f1 <-> '0,1';

SELECT * FROM point_tbl WHERE f1 <@ '(-10,-10),(10,10)':: box ORDER BY f1 <-> '0,1';

SELECT * FROM gpolygon_tbl ORDER BY f1 <-> '(0,0)'::point LIMIT 10;

SELECT circle_center(f1), round(radius(f1)) as radius FROM gcircle_tbl ORDER BY f1 <-> '(200,300)'::point LIMIT 10;

-- Now check the results from plain indexscan
SET enable_seqscan = OFF;
SET enable_indexscan = ON;
SET enable_bitmapscan = OFF;

EXPLAIN (COSTS OFF)
SELECT * FROM fast_emp4000
    WHERE home_base <@ '(200,200),(2000,1000)'::box
    ORDER BY (home_base[0])[0];
SELECT * FROM fast_emp4000
    WHERE home_base <@ '(200,200),(2000,1000)'::box
    ORDER BY (home_base[0])[0];

EXPLAIN (COSTS OFF)
SELECT count(*) FROM fast_emp4000 WHERE home_base && '(1000,1000,0,0)'::box;
SELECT count(*) FROM fast_emp4000 WHERE home_base && '(1000,1000,0,0)'::box;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM fast_emp4000 WHERE home_base IS NULL;
SELECT count(*) FROM fast_emp4000 WHERE home_base IS NULL;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM gpolygon_tbl WHERE f1 && '(1000,1000,0,0)'::polygon;
SELECT count(*) FROM gpolygon_tbl WHERE f1 && '(1000,1000,0,0)'::polygon;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM gcircle_tbl WHERE f1 && '<(500,500),500>'::circle;
SELECT count(*) FROM gcircle_tbl WHERE f1 && '<(500,500),500>'::circle;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM point_tbl WHERE f1 <@ box '(0,0,100,100)';
SELECT count(*) FROM point_tbl WHERE f1 <@ box '(0,0,100,100)';

EXPLAIN (COSTS OFF)
SELECT count(*) FROM point_tbl WHERE box '(0,0,100,100)' @> f1;
SELECT count(*) FROM point_tbl WHERE box '(0,0,100,100)' @> f1;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM point_tbl WHERE f1 <@ polygon '(0,0),(0,100),(100,100),(50,50),(100,0),(0,0)';
SELECT count(*) FROM point_tbl WHERE f1 <@ polygon '(0,0),(0,100),(100,100),(50,50),(100,0),(0,0)';

EXPLAIN (COSTS OFF)
SELECT count(*) FROM point_tbl WHERE f1 <@ circle '<(50,50),50>';
SELECT count(*) FROM point_tbl WHERE f1 <@ circle '<(50,50),50>';

EXPLAIN (COSTS OFF)
SELECT count(*) FROM point_tbl p WHERE p.f1 << '(0.0, 0.0)';
SELECT count(*) FROM point_tbl p WHERE p.f1 << '(0.0, 0.0)';

EXPLAIN (COSTS OFF)
SELECT count(*) FROM point_tbl p WHERE p.f1 >> '(0.0, 0.0)';
SELECT count(*) FROM point_tbl p WHERE p.f1 >> '(0.0, 0.0)';

EXPLAIN (COSTS OFF)
SELECT count(*) FROM point_tbl p WHERE p.f1 <<| '(0.0, 0.0)';
SELECT count(*) FROM point_tbl p WHERE p.f1 <<| '(0.0, 0.0)';

EXPLAIN (COSTS OFF)
SELECT count(*) FROM point_tbl p WHERE p.f1 |>> '(0.0, 0.0)';
SELECT count(*) FROM point_tbl p WHERE p.f1 |>> '(0.0, 0.0)';

EXPLAIN (COSTS OFF)
SELECT count(*) FROM point_tbl p WHERE p.f1 ~= '(-5, -12)';
SELECT count(*) FROM point_tbl p WHERE p.f1 ~= '(-5, -12)';

EXPLAIN (COSTS OFF)
SELECT * FROM point_tbl ORDER BY f1 <-> '0,1';
SELECT * FROM point_tbl ORDER BY f1 <-> '0,1';

EXPLAIN (COSTS OFF)
SELECT * FROM point_tbl WHERE f1 IS NULL;
SELECT * FROM point_tbl WHERE f1 IS NULL;

EXPLAIN (COSTS OFF)
SELECT * FROM point_tbl WHERE f1 IS NOT NULL ORDER BY f1 <-> '0,1';
SELECT * FROM point_tbl WHERE f1 IS NOT NULL ORDER BY f1 <-> '0,1';

EXPLAIN (COSTS OFF)
SELECT * FROM point_tbl WHERE f1 <@ '(-10,-10),(10,10)':: box ORDER BY f1 <-> '0,1';
SELECT * FROM point_tbl WHERE f1 <@ '(-10,-10),(10,10)':: box ORDER BY f1 <-> '0,1';

EXPLAIN (COSTS OFF)
SELECT * FROM gpolygon_tbl ORDER BY f1 <-> '(0,0)'::point LIMIT 10;
SELECT * FROM gpolygon_tbl ORDER BY f1 <-> '(0,0)'::point LIMIT 10;

EXPLAIN (COSTS OFF)
SELECT circle_center(f1), round(radius(f1)) as radius FROM gcircle_tbl ORDER BY f1 <-> '(200,300)'::point LIMIT 10;
SELECT circle_center(f1), round(radius(f1)) as radius FROM gcircle_tbl ORDER BY f1 <-> '(200,300)'::point LIMIT 10;

EXPLAIN (COSTS OFF)
SELECT point(x,x), (SELECT f1 FROM gpolygon_tbl ORDER BY f1 <-> point(x,x) LIMIT 1) as c FROM generate_series(0,10,1) x;
SELECT point(x,x), (SELECT f1 FROM gpolygon_tbl ORDER BY f1 <-> point(x,x) LIMIT 1) as c FROM generate_series(0,10,1) x;

-- Now check the results from bitmap indexscan
SET enable_seqscan = OFF;
SET enable_indexscan = OFF;
SET enable_bitmapscan = ON;

EXPLAIN (COSTS OFF)
SELECT * FROM point_tbl WHERE f1 <@ '(-10,-10),(10,10)':: box ORDER BY f1 <-> '0,1';
SELECT * FROM point_tbl WHERE f1 <@ '(-10,-10),(10,10)':: box ORDER BY f1 <-> '0,1';

RESET enable_seqscan;
RESET enable_indexscan;
RESET enable_bitmapscan;

--
-- GIN over int[] and text[]
--
-- Note: GIN currently supports only bitmap scans, not plain indexscans
--

CREATE TABLE array_index_op_test (
	seqno		int4,
	i			int4[],
	t			text[]
);

\set filename :abs_srcdir '/data/array.data'
COPY array_index_op_test FROM :'filename';
ANALYZE array_index_op_test;

SELECT * FROM array_index_op_test WHERE i = '{NULL}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i @> '{NULL}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i && '{NULL}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i <@ '{NULL}' ORDER BY seqno;

SET enable_seqscan = OFF;
SET enable_indexscan = OFF;
SET enable_bitmapscan = ON;

CREATE INDEX intarrayidx ON array_index_op_test USING gin (i);

explain (costs off)
SELECT * FROM array_index_op_test WHERE i @> '{32}' ORDER BY seqno;

SELECT * FROM array_index_op_test WHERE i @> '{32}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i && '{32}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i @> '{17}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i && '{17}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i @> '{32,17}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i && '{32,17}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i <@ '{38,34,32,89}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i = '{47,77}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i = '{}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i @> '{}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i && '{}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i <@ '{}' ORDER BY seqno;

CREATE INDEX textarrayidx ON array_index_op_test USING gin (t);

explain (costs off)
SELECT * FROM array_index_op_test WHERE t @> '{AAAAAAAA72908}' ORDER BY seqno;

SELECT * FROM array_index_op_test WHERE t @> '{AAAAAAAA72908}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t && '{AAAAAAAA72908}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t @> '{AAAAAAAAAA646}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t && '{AAAAAAAAAA646}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t @> '{AAAAAAAA72908,AAAAAAAAAA646}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t && '{AAAAAAAA72908,AAAAAAAAAA646}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t <@ '{AAAAAAAA72908,AAAAAAAAAAAAAAAAAAA17075,AA88409,AAAAAAAAAAAAAAAAAA36842,AAAAAAA48038,AAAAAAAAAAAAAA10611}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t = '{AAAAAAAAAA646,A87088}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t = '{}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t @> '{}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t && '{}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t <@ '{}' ORDER BY seqno;

-- And try it with a multicolumn GIN index

DROP INDEX intarrayidx, textarrayidx;

CREATE INDEX botharrayidx ON array_index_op_test USING gin (i, t);

SELECT * FROM array_index_op_test WHERE i @> '{32}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i && '{32}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t @> '{AAAAAAA80240}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t && '{AAAAAAA80240}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i @> '{32}' AND t && '{AAAAAAA80240}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE i && '{32}' AND t @> '{AAAAAAA80240}' ORDER BY seqno;
SELECT * FROM array_index_op_test WHERE t = '{}' ORDER BY seqno;

RESET enable_seqscan;
RESET enable_indexscan;
RESET enable_bitmapscan;

--
-- Try a GIN index with a lot of items with same key. (GIN creates a posting
-- tree when there are enough duplicates)
--
CREATE TABLE array_gin_test (a int[]);

INSERT INTO array_gin_test SELECT ARRAY[1, g%5, g] FROM generate_series(1, 10000) g;

CREATE INDEX array_gin_test_idx ON array_gin_test USING gin (a);

SELECT COUNT(*) FROM array_gin_test WHERE a @> '{2}';

DROP TABLE array_gin_test;

--
-- Test GIN index's reloptions
--
CREATE INDEX gin_relopts_test ON array_index_op_test USING gin (i)
  WITH (FASTUPDATE=on, GIN_PENDING_LIST_LIMIT=128);
\d+ gin_relopts_test

--
-- HASH
--
CREATE UNLOGGED TABLE unlogged_hash_table (id int4);
CREATE INDEX unlogged_hash_index ON unlogged_hash_table USING hash (id int4_ops);
DROP TABLE unlogged_hash_table;

-- CREATE INDEX hash_ovfl_index ON hash_ovfl_heap USING hash (x int4_ops);

-- Test hash index build tuplesorting.  Force hash tuplesort using low
-- maintenance_work_mem setting and fillfactor:
SET maintenance_work_mem = '1MB';
CREATE INDEX hash_tuplesort_idx ON tenk1 USING hash (stringu1 name_ops) WITH (fillfactor = 10);
EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1 WHERE stringu1 = 'TVAAAA';
SELECT count(*) FROM tenk1 WHERE stringu1 = 'TVAAAA';
-- OR-clauses shouldn't be transformed into SAOP because hash indexes don't
-- support SAOP scans.
SET enable_seqscan = off;
EXPLAIN (COSTS OFF)
SELECT COUNT(*) FROM tenk1 WHERE stringu1 = 'TVAAAA' OR  stringu1 = 'TVAAAB';
RESET enable_seqscan;
DROP INDEX hash_tuplesort_idx;
RESET maintenance_work_mem;


--
-- Test unique null behavior
--
CREATE TABLE unique_tbl (i int, t text);

CREATE UNIQUE INDEX unique_idx1 ON unique_tbl (i) NULLS DISTINCT;
CREATE UNIQUE INDEX unique_idx2 ON unique_tbl (i) NULLS NOT DISTINCT;

INSERT INTO unique_tbl VALUES (1, 'one');
INSERT INTO unique_tbl VALUES (2, 'two');
INSERT INTO unique_tbl VALUES (3, 'three');
INSERT INTO unique_tbl VALUES (4, 'four');
INSERT INTO unique_tbl VALUES (5, 'one');
INSERT INTO unique_tbl (t) VALUES ('six');
INSERT INTO unique_tbl (t) VALUES ('seven');  -- error from unique_idx2

DROP INDEX unique_idx1, unique_idx2;

INSERT INTO unique_tbl (t) VALUES ('seven');

-- build indexes on filled table
CREATE UNIQUE INDEX unique_idx3 ON unique_tbl (i) NULLS DISTINCT;  -- ok
CREATE UNIQUE INDEX unique_idx4 ON unique_tbl (i) NULLS NOT DISTINCT;  -- error

DELETE FROM unique_tbl WHERE t = 'seven';

CREATE UNIQUE INDEX unique_idx4 ON unique_tbl (i) NULLS NOT DISTINCT;  -- ok now

\d unique_tbl
\d unique_idx3
\d unique_idx4
SELECT pg_get_indexdef('unique_idx3'::regclass);
SELECT pg_get_indexdef('unique_idx4'::regclass);

DROP TABLE unique_tbl;


--
-- Test functional index
--
CREATE TABLE func_index_heap (f1 text, f2 text);
CREATE UNIQUE INDEX func_index_index on func_index_heap (textcat(f1,f2));

INSERT INTO func_index_heap VALUES('ABC','DEF');
INSERT INTO func_index_heap VALUES('AB','CDEFG');
INSERT INTO func_index_heap VALUES('QWE','RTY');
-- this should fail because of unique index:
INSERT INTO func_index_heap VALUES('ABCD', 'EF');
-- but this shouldn't:
INSERT INTO func_index_heap VALUES('QWERTY');

-- while we're here, see that the metadata looks sane
\d func_index_heap
\d func_index_index


--
-- Same test, expressional index
--
DROP TABLE func_index_heap;
CREATE TABLE func_index_heap (f1 text, f2 text);
CREATE UNIQUE INDEX func_index_index on func_index_heap ((f1 || f2) text_ops);

INSERT INTO func_index_heap VALUES('ABC','DEF');
INSERT INTO func_index_heap VALUES('AB','CDEFG');
INSERT INTO func_index_heap VALUES('QWE','RTY');
-- this should fail because of unique index:
INSERT INTO func_index_heap VALUES('ABCD', 'EF');
-- but this shouldn't:
INSERT INTO func_index_heap VALUES('QWERTY');

-- this should fail because of unsafe column type (anonymous record)
create index on func_index_heap ((f1 || f2), (row(f1, f2)));

-- but this is allowed:
create index on func_index_heap ((func_index_heap.*));

-- while we're here, see that the metadata looks sane
\d func_index_heap
\d func_index_index
\d func_index_heap_func_index_heap_idx


--
-- Test unique index with included columns
--
CREATE TABLE covering_index_heap (f1 int, f2 int, f3 text);
CREATE UNIQUE INDEX covering_index_index on covering_index_heap (f1,f2) INCLUDE(f3);

INSERT INTO covering_index_heap VALUES(1,1,'AAA');
INSERT INTO covering_index_heap VALUES(1,2,'AAA');
-- this should fail because of unique index on f1,f2:
INSERT INTO covering_index_heap VALUES(1,2,'BBB');
-- and this shouldn't:
INSERT INTO covering_index_heap VALUES(1,4,'AAA');
-- Try to build index on table that already contains data
CREATE UNIQUE INDEX covering_pkey on covering_index_heap (f1,f2) INCLUDE(f3);
-- Try to use existing covering index as primary key
ALTER TABLE covering_index_heap ADD CONSTRAINT covering_pkey PRIMARY KEY USING INDEX
covering_pkey;
DROP TABLE covering_index_heap;

--
-- Try some concurrent index builds
--
-- Unfortunately this only tests about half the code paths because there are
-- no concurrent updates happening to the table at the same time.

CREATE TABLE concur_heap (f1 text, f2 text);
-- empty table
CREATE INDEX CONCURRENTLY concur_index1 ON concur_heap(f2,f1);
CREATE INDEX CONCURRENTLY IF NOT EXISTS concur_index1 ON concur_heap(f2,f1);
INSERT INTO concur_heap VALUES  ('a','b');
INSERT INTO concur_heap VALUES  ('b','b');
-- unique index
CREATE UNIQUE INDEX CONCURRENTLY concur_index2 ON concur_heap(f1);
CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS concur_index2 ON concur_heap(f1);
-- check if constraint is set up properly to be enforced
INSERT INTO concur_heap VALUES ('b','x');
-- check if constraint is enforced properly at build time
CREATE UNIQUE INDEX CONCURRENTLY concur_index3 ON concur_heap(f2);
-- test that expression indexes and partial indexes work concurrently
CREATE INDEX CONCURRENTLY concur_index4 on concur_heap(f2) WHERE f1='a';
CREATE INDEX CONCURRENTLY concur_index5 on concur_heap(f2) WHERE f1='x';
-- here we also check that you can default the index name
CREATE INDEX CONCURRENTLY on concur_heap((f2||f1));
-- You can't do a concurrent index build in a transaction
BEGIN;
CREATE INDEX CONCURRENTLY concur_index7 ON concur_heap(f1);
COMMIT;
-- test where predicate is able to do a transactional update during
-- a concurrent build before switching pg_index state flags.
CREATE FUNCTION predicate_stable() RETURNS bool IMMUTABLE
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE 'SELECT txid_current()';
  RETURN true;
END; $$;
CREATE INDEX CONCURRENTLY concur_index8 ON concur_heap (f1)
  WHERE predicate_stable();
DROP INDEX concur_index8;
DROP FUNCTION predicate_stable();

-- But you can do a regular index build in a transaction
BEGIN;
CREATE INDEX std_index on concur_heap(f2);
COMMIT;

-- Failed builds are left invalid by VACUUM FULL, fixed by REINDEX
VACUUM FULL concur_heap;
REINDEX TABLE concur_heap;
DELETE FROM concur_heap WHERE f1 = 'b';
VACUUM FULL concur_heap;
\d concur_heap
REINDEX TABLE concur_heap;
\d concur_heap

-- Temporary tables with concurrent builds and on-commit actions
-- CONCURRENTLY used with CREATE INDEX and DROP INDEX is ignored.
-- PRESERVE ROWS, the default.
CREATE TEMP TABLE concur_temp (f1 int, f2 text)
  ON COMMIT PRESERVE ROWS;
INSERT INTO concur_temp VALUES (1, 'foo'), (2, 'bar');
CREATE INDEX CONCURRENTLY concur_temp_ind ON concur_temp(f1);
DROP INDEX CONCURRENTLY concur_temp_ind;
DROP TABLE concur_temp;
-- ON COMMIT DROP
BEGIN;
CREATE TEMP TABLE concur_temp (f1 int, f2 text)
  ON COMMIT DROP;
INSERT INTO concur_temp VALUES (1, 'foo'), (2, 'bar');
-- Fails when running in a transaction.
CREATE INDEX CONCURRENTLY concur_temp_ind ON concur_temp(f1);
COMMIT;
-- ON COMMIT DELETE ROWS
CREATE TEMP TABLE concur_temp (f1 int, f2 text)
  ON COMMIT DELETE ROWS;
INSERT INTO concur_temp VALUES (1, 'foo'), (2, 'bar');
CREATE INDEX CONCURRENTLY concur_temp_ind ON concur_temp(f1);
DROP INDEX CONCURRENTLY concur_temp_ind;
DROP TABLE concur_temp;

--
-- Try some concurrent index drops
--
DROP INDEX CONCURRENTLY "concur_index2";				-- works
DROP INDEX CONCURRENTLY IF EXISTS "concur_index2";		-- notice

-- failures
DROP INDEX CONCURRENTLY "concur_index2", "concur_index3";
BEGIN;
DROP INDEX CONCURRENTLY "concur_index5";
ROLLBACK;

-- successes
DROP INDEX CONCURRENTLY IF EXISTS "concur_index3";
DROP INDEX CONCURRENTLY "concur_index4";
DROP INDEX CONCURRENTLY "concur_index5";
DROP INDEX CONCURRENTLY "concur_index1";
DROP INDEX CONCURRENTLY "concur_heap_f2_f1_idx";

\d concur_heap

DROP TABLE concur_heap;

--
-- Test ADD CONSTRAINT USING INDEX
--

CREATE TABLE cwi_test( a int , b varchar(10), c char);

-- add some data so that all tests have something to work with.

INSERT INTO cwi_test VALUES(1, 2), (3, 4), (5, 6);

CREATE UNIQUE INDEX cwi_uniq_idx ON cwi_test(a , b);
ALTER TABLE cwi_test ADD primary key USING INDEX cwi_uniq_idx;

\d cwi_test
\d cwi_uniq_idx

CREATE UNIQUE INDEX cwi_uniq2_idx ON cwi_test(b , a);
ALTER TABLE cwi_test DROP CONSTRAINT cwi_uniq_idx,
	ADD CONSTRAINT cwi_replaced_pkey PRIMARY KEY
		USING INDEX cwi_uniq2_idx;

\d cwi_test
\d cwi_replaced_pkey

DROP INDEX cwi_replaced_pkey;	-- Should fail; a constraint depends on it

-- Check that non-default index options are rejected
CREATE UNIQUE INDEX cwi_uniq3_idx ON cwi_test(a desc);
ALTER TABLE cwi_test ADD UNIQUE USING INDEX cwi_uniq3_idx;  -- fail
CREATE UNIQUE INDEX cwi_uniq4_idx ON cwi_test(b collate "POSIX");
ALTER TABLE cwi_test ADD UNIQUE USING INDEX cwi_uniq4_idx;  -- fail

DROP TABLE cwi_test;

-- ADD CONSTRAINT USING INDEX is forbidden on partitioned tables
CREATE TABLE cwi_test(a int) PARTITION BY hash (a);
create unique index on cwi_test (a);
alter table cwi_test add primary key using index cwi_test_a_idx ;
DROP TABLE cwi_test;

-- PRIMARY KEY constraint cannot be backed by a NULLS NOT DISTINCT index
CREATE TABLE cwi_test(a int, b int);
CREATE UNIQUE INDEX cwi_a_nnd ON cwi_test (a) NULLS NOT DISTINCT;
ALTER TABLE cwi_test ADD PRIMARY KEY USING INDEX cwi_a_nnd;
DROP TABLE cwi_test;

--
-- Check handling of indexes on system columns
--
CREATE TABLE syscol_table (a INT);

-- System columns cannot be indexed
CREATE INDEX ON syscol_table (ctid);

-- nor used in expressions
CREATE INDEX ON syscol_table ((ctid >= '(1000,0)'));

-- nor used in predicates
CREATE INDEX ON syscol_table (a) WHERE ctid >= '(1000,0)';

DROP TABLE syscol_table;

--
-- Tests for IS NULL/IS NOT NULL with b-tree indexes
--

CREATE TABLE onek_with_null AS SELECT unique1, unique2 FROM onek;
INSERT INTO onek_with_null(unique1, unique2)
VALUES (NULL, -1), (NULL, 2_147_483_647), (NULL, NULL),
       (100, NULL), (500, NULL);
CREATE UNIQUE INDEX onek_nulltest ON onek_with_null (unique2,unique1);

SET enable_seqscan = OFF;
SET enable_indexscan = ON;
SET enable_bitmapscan = ON;

SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique2 IS NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NOT NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique2 IS NOT NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NOT NULL AND unique1 > 500;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique1 > 500;
SELECT unique1, unique2 FROM onek_with_null WHERE unique1 = 500 ORDER BY unique2 DESC, unique1 DESC LIMIT 1;

DROP INDEX onek_nulltest;

CREATE UNIQUE INDEX onek_nulltest ON onek_with_null (unique2 desc,unique1);

SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique2 IS NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NOT NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique2 IS NOT NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NOT NULL AND unique1 > 500;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique1 > 500;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique2 IN (-1, 0, 1);
SELECT unique1, unique2 FROM onek_with_null WHERE unique1 = 500 ORDER BY unique2 DESC, unique1 DESC LIMIT 1;

DROP INDEX onek_nulltest;

CREATE UNIQUE INDEX onek_nulltest ON onek_with_null (unique2 desc nulls last,unique1);

SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique2 IS NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NOT NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique2 IS NOT NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NOT NULL AND unique1 > 500;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique1 > 500;
SELECT unique1, unique2 FROM onek_with_null WHERE unique1 = 500 ORDER BY unique2 DESC, unique1 DESC LIMIT 1;

DROP INDEX onek_nulltest;

CREATE UNIQUE INDEX onek_nulltest ON onek_with_null (unique2  nulls first,unique1);

SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique2 IS NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NOT NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique2 IS NOT NULL;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NOT NULL AND unique1 > 500;
SELECT count(*) FROM onek_with_null WHERE unique1 IS NULL AND unique1 > 500;
SELECT unique1, unique2 FROM onek_with_null WHERE unique1 = 500 ORDER BY unique2 DESC, unique1 DESC LIMIT 1;

DROP INDEX onek_nulltest;

-- Check initial-positioning logic too

CREATE UNIQUE INDEX onek_nulltest ON onek_with_null (unique2);

SET enable_seqscan = OFF;
SET enable_indexscan = ON;
SET enable_bitmapscan = OFF;

SELECT unique1, unique2 FROM onek_with_null
  ORDER BY unique2 LIMIT 2;
SELECT unique1, unique2 FROM onek_with_null WHERE unique2 >= -1
  ORDER BY unique2 LIMIT 2;
SELECT unique1, unique2 FROM onek_with_null WHERE unique2 >= 0
  ORDER BY unique2 LIMIT 2;

SELECT unique1, unique2 FROM onek_with_null
  ORDER BY unique2 DESC LIMIT 5;
SELECT unique1, unique2 FROM onek_with_null WHERE unique2 >= -1
  ORDER BY unique2 DESC LIMIT 3;
SELECT unique1, unique2 FROM onek_with_null WHERE unique2 < 999
  ORDER BY unique2 DESC LIMIT 2;

RESET enable_seqscan;
RESET enable_indexscan;
RESET enable_bitmapscan;

DROP TABLE onek_with_null;

--
-- Check bitmap index path planning
--

EXPLAIN (COSTS OFF)
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1 OR tenthous = 3 OR tenthous = 42 OR tenthous = 0);
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1 OR tenthous = 3 OR tenthous = 42 OR tenthous = 0);

EXPLAIN (COSTS OFF)
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1 OR tenthous = (SELECT 1 + 2) OR tenthous = 42);
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1 OR tenthous = (SELECT 1 + 2) OR tenthous = 42);

EXPLAIN (COSTS OFF)
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1 OR tenthous = 3 OR tenthous = 42 OR tenthous IS NULL);

EXPLAIN (COSTS OFF)
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1::int2 OR tenthous::int2 = 3::int8 OR tenthous = 42::int8);

EXPLAIN (COSTS OFF)
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1::int2 OR tenthous::int2 = 3::int8 OR tenthous::int2 = 42::int8);


EXPLAIN (COSTS OFF)
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1::int2 OR tenthous = 3::int8 OR tenthous = 42::int8);

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1
  WHERE hundred = 42 AND (thousand = 42 OR thousand = 99);
SELECT count(*) FROM tenk1
  WHERE hundred = 42 AND (thousand = 42 OR thousand = 99);

EXPLAIN (COSTS OFF)
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1 OR tenthous = 3 OR tenthous = 42);
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1 OR tenthous = 3 OR tenthous = 42);

EXPLAIN (COSTS OFF)
SELECT * FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1::numeric OR tenthous = 3::int4 OR tenthous = 42::numeric);

EXPLAIN (COSTS OFF)
SELECT * FROM tenk1
  WHERE tenthous = 1::numeric OR tenthous = 3::int4 OR tenthous = 42::numeric;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1 t1
  WHERE t1.thousand = 42 OR t1.thousand = (SELECT t2.tenthous FROM tenk1 t2 WHERE t2.thousand = t1.tenthous + 1 LIMIT 1);
SELECT count(*) FROM tenk1 t1
  WHERE t1.thousand = 42 OR t1.thousand = (SELECT t2.tenthous FROM tenk1 t2 WHERE t2.thousand = t1.tenthous + 1 LIMIT 1);

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1
  WHERE hundred = 42 AND (thousand = 42 OR thousand = 99);
SELECT count(*) FROM tenk1
  WHERE hundred = 42 AND (thousand = 42 OR thousand = 99);

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1
  WHERE hundred = 42 AND (thousand < 42 OR thousand < 99 OR 43 > thousand OR 42 > thousand);
SELECT count(*) FROM tenk1
  WHERE hundred = 42 AND (thousand < 42 OR thousand < 99 OR 43 > thousand OR 42 > thousand);

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1 OR tenthous = 3) OR thousand = 41;
SELECT count(*) FROM tenk1
  WHERE thousand = 42 AND (tenthous = 1 OR tenthous = 3) OR thousand = 41;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1
  WHERE hundred = 42 AND (thousand = 42 OR thousand = 99 OR tenthous < 2) OR thousand = 41;
SELECT count(*) FROM tenk1
  WHERE hundred = 42 AND (thousand = 42 OR thousand = 99 OR tenthous < 2) OR thousand = 41;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1
  WHERE hundred = 42 AND (thousand = 42 OR thousand = 41 OR thousand = 99 AND tenthous = 2);
SELECT count(*) FROM tenk1
  WHERE hundred = 42 AND (thousand = 42 OR thousand = 41 OR thousand = 99 AND tenthous = 2);

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1, tenk2
  WHERE tenk1.hundred = 42 AND (tenk2.thousand = 42 OR tenk1.thousand = 41 OR tenk2.tenthous = 2) AND
  tenk2.hundred = tenk1.hundred;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1, tenk2
  WHERE tenk1.hundred = 42 AND (tenk2.thousand = 42 OR tenk2.thousand = 41 OR tenk2.tenthous = 2) AND
  tenk2.hundred = tenk1.hundred;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1 JOIN tenk2 ON
  tenk1.hundred = 42 AND (tenk2.thousand = 42 OR tenk2.thousand = 41 OR tenk2.tenthous = 2) AND
  tenk2.hundred = tenk1.hundred;

EXPLAIN (COSTS OFF)
SELECT count(*) FROM tenk1 LEFT JOIN tenk2 ON
  tenk1.hundred = 42 AND (tenk2.thousand = 42 OR tenk2.thousand = 41 OR tenk2.tenthous = 2) AND
  tenk2.hundred = tenk1.hundred;
--
-- Check behavior with duplicate index column contents
--

CREATE TABLE dupindexcols AS
  SELECT unique1 as id, stringu2::text as f1 FROM tenk1;
CREATE INDEX dupindexcols_i ON dupindexcols (f1, id, f1 text_pattern_ops);
ANALYZE dupindexcols;

EXPLAIN (COSTS OFF)
  SELECT count(*) FROM dupindexcols
    WHERE f1 BETWEEN 'WA' AND 'ZZZ' and id < 1000 and f1 ~<~ 'YX';
SELECT count(*) FROM dupindexcols
  WHERE f1 BETWEEN 'WA' AND 'ZZZ' and id < 1000 and f1 ~<~ 'YX';

--
-- Check that index scans with SAOP array and/or skip array indexquals
-- return rows in index order
--

explain (costs off)
SELECT unique1 FROM tenk1
WHERE unique1 IN (1,42,7)
ORDER BY unique1;

SELECT unique1 FROM tenk1
WHERE unique1 IN (1,42,7)
ORDER BY unique1;

-- Skip array on "thousand", SAOP array on "tenthous":
explain (costs off)
SELECT thousand, tenthous FROM tenk1
WHERE thousand < 2 AND tenthous IN (1001,3000)
ORDER BY thousand;

SELECT thousand, tenthous FROM tenk1
WHERE thousand < 2 AND tenthous IN (1001,3000)
ORDER BY thousand;

-- Skip array on "thousand", SAOP array on "tenthous", backward scan:
explain (costs off)
SELECT thousand, tenthous FROM tenk1
WHERE thousand < 2 AND tenthous IN (1001,3000)
ORDER BY thousand DESC, tenthous DESC;

SELECT thousand, tenthous FROM tenk1
WHERE thousand < 2 AND tenthous IN (1001,3000)
ORDER BY thousand DESC, tenthous DESC;

explain (costs off)
SELECT thousand, tenthous FROM tenk1
WHERE thousand > 995 and tenthous in (998, 999)
ORDER BY thousand desc;

SELECT thousand, tenthous FROM tenk1
WHERE thousand > 995 and tenthous in (998, 999)
ORDER BY thousand desc;

--
-- Check elimination of redundant and contradictory index quals
--
explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 = ANY('{7, 8, 9}');

SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 = ANY('{7, 8, 9}');

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 = ANY('{7, 14, 22}') and unique1 = ANY('{33, 44}'::bigint[]);

SELECT unique1 FROM tenk1 WHERE unique1 = ANY('{7, 14, 22}') and unique1 = ANY('{33, 44}'::bigint[]);

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 = ANY(NULL);

SELECT unique1 FROM tenk1 WHERE unique1 = ANY(NULL);

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 = ANY('{NULL,NULL,NULL}');

SELECT unique1 FROM tenk1 WHERE unique1 = ANY('{NULL,NULL,NULL}');

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 IS NULL AND unique1 IS NULL;

SELECT unique1 FROM tenk1 WHERE unique1 IS NULL AND unique1 IS NULL;

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 = 1;

SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 = 1;

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 = 12345;

SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 = 12345;

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 >= 42;

SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 >= 42;

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 > 42;

SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 > 42;

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 > 9996 and unique1 >= 9999;

SELECT unique1 FROM tenk1 WHERE unique1 > 9996 and unique1 >= 9999;

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 < 3 and unique1 <= 3;

SELECT unique1 FROM tenk1 WHERE unique1 < 3 and unique1 <= 3;

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 < 3 and unique1 < (-1)::bigint;

SELECT unique1 FROM tenk1 WHERE unique1 < 3 and unique1 < (-1)::bigint;

explain (costs off)
SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 < (-1)::bigint;

SELECT unique1 FROM tenk1 WHERE unique1 IN (1, 42, 7) and unique1 < (-1)::bigint;

explain (costs off)
SELECT unique1 FROM tenk1 WHERE (thousand, tenthous) > (NULL, 5);

SELECT unique1 FROM tenk1 WHERE (thousand, tenthous) > (NULL, 5);

-- Skip array redundancy (pair of redundant low_compare inequalities)
explain (costs off)
SELECT thousand, tenthous FROM tenk1
WHERE thousand > -1 and thousand >= 0 AND tenthous = 3000
ORDER BY thousand;

SELECT thousand, tenthous FROM tenk1
WHERE thousand > -1 and thousand >= 0 AND tenthous = 3000
ORDER BY thousand;

-- Skip array redundancy (pair of redundant high_compare inequalities)
explain (costs off)
SELECT thousand, tenthous FROM tenk1
WHERE thousand < 3 and thousand <= 2 AND tenthous = 1001
ORDER BY thousand;

SELECT thousand, tenthous FROM tenk1
WHERE thousand < 3 and thousand <= 2 AND tenthous = 1001
ORDER BY thousand;

-- Skip array preprocessing increments "thousand > -1" to  "thousand >= 0"
explain (costs off)
SELECT thousand, tenthous FROM tenk1
WHERE thousand > -1 AND tenthous IN (1001,3000)
ORDER BY thousand limit 2;

SELECT thousand, tenthous FROM tenk1
WHERE thousand > -1 AND tenthous IN (1001,3000)
ORDER BY thousand limit 2;

--
-- Check elimination of constant-NULL subexpressions
--

explain (costs off)
  select * from tenk1 where (thousand, tenthous) in ((1,1001), (null,null));

--
-- Check matching of boolean index columns to WHERE conditions and sort keys
--

create temp table boolindex (b bool, i int, unique(b, i), junk float);

explain (costs off)
  select * from boolindex order by b, i limit 10;
explain (costs off)
  select * from boolindex where b order by i limit 10;
explain (costs off)
  select * from boolindex where b = true order by i desc limit 10;
explain (costs off)
  select * from boolindex where not b order by i limit 10;
explain (costs off)
  select * from boolindex where b is true order by i desc limit 10;
explain (costs off)
  select * from boolindex where b is false order by i desc limit 10;

--
-- REINDEX (VERBOSE)
--
CREATE TABLE reindex_verbose(id integer primary key);
\set VERBOSITY terse \\ -- suppress machine-dependent details
REINDEX (VERBOSE) TABLE reindex_verbose;
\set VERBOSITY default
DROP TABLE reindex_verbose;

--
-- REINDEX CONCURRENTLY
--
CREATE TABLE concur_reindex_tab (c1 int);
-- REINDEX
REINDEX TABLE concur_reindex_tab; -- notice
REINDEX (CONCURRENTLY) TABLE concur_reindex_tab; -- notice
ALTER TABLE concur_reindex_tab ADD COLUMN c2 text; -- add toast index
-- Normal index with integer column
CREATE UNIQUE INDEX concur_reindex_ind1 ON concur_reindex_tab(c1);
-- Normal index with text column
CREATE INDEX concur_reindex_ind2 ON concur_reindex_tab(c2);
-- UNIQUE index with expression
CREATE UNIQUE INDEX concur_reindex_ind3 ON concur_reindex_tab(abs(c1));
-- Duplicate column names
CREATE INDEX concur_reindex_ind4 ON concur_reindex_tab(c1, c1, c2);
-- Create table for check on foreign key dependence switch with indexes swapped
ALTER TABLE concur_reindex_tab ADD PRIMARY KEY USING INDEX concur_reindex_ind1;
CREATE TABLE concur_reindex_tab2 (c1 int REFERENCES concur_reindex_tab);
INSERT INTO concur_reindex_tab VALUES  (1, 'a');
INSERT INTO concur_reindex_tab VALUES  (2, 'a');
-- Reindex concurrently of exclusion constraint currently not supported
CREATE TABLE concur_reindex_tab3 (c1 int, c2 int4range, EXCLUDE USING gist (c2 WITH &&));
INSERT INTO concur_reindex_tab3 VALUES  (3, '[1,2]');
REINDEX INDEX CONCURRENTLY  concur_reindex_tab3_c2_excl;  -- error
REINDEX TABLE CONCURRENTLY concur_reindex_tab3;  -- succeeds with warning
INSERT INTO concur_reindex_tab3 VALUES  (4, '[2,4]');
-- Check materialized views
CREATE MATERIALIZED VIEW concur_reindex_matview AS SELECT * FROM concur_reindex_tab;
-- Dependency lookup before and after the follow-up REINDEX commands.
-- These should remain consistent.
SELECT pg_describe_object(classid, objid, objsubid) as obj,
       pg_describe_object(refclassid,refobjid,refobjsubid) as objref,
       deptype
FROM pg_depend
WHERE classid = 'pg_class'::regclass AND
  objid in ('concur_reindex_tab'::regclass,
            'concur_reindex_ind1'::regclass,
	    'concur_reindex_ind2'::regclass,
	    'concur_reindex_ind3'::regclass,
	    'concur_reindex_ind4'::regclass,
	    'concur_reindex_matview'::regclass)
  ORDER BY 1, 2;
REINDEX INDEX CONCURRENTLY concur_reindex_ind1;
REINDEX TABLE CONCURRENTLY concur_reindex_tab;
REINDEX TABLE CONCURRENTLY concur_reindex_matview;
SELECT pg_describe_object(classid, objid, objsubid) as obj,
       pg_describe_object(refclassid,refobjid,refobjsubid) as objref,
       deptype
FROM pg_depend
WHERE classid = 'pg_class'::regclass AND
  objid in ('concur_reindex_tab'::regclass,
            'concur_reindex_ind1'::regclass,
	    'concur_reindex_ind2'::regclass,
	    'concur_reindex_ind3'::regclass,
	    'concur_reindex_ind4'::regclass,
	    'concur_reindex_matview'::regclass)
  ORDER BY 1, 2;
-- Check that comments are preserved
CREATE TABLE testcomment (i int);
CREATE INDEX testcomment_idx1 ON testcomment (i);
COMMENT ON INDEX testcomment_idx1 IS 'test comment';
SELECT obj_description('testcomment_idx1'::regclass, 'pg_class');
REINDEX TABLE testcomment;
SELECT obj_description('testcomment_idx1'::regclass, 'pg_class');
REINDEX TABLE CONCURRENTLY testcomment ;
SELECT obj_description('testcomment_idx1'::regclass, 'pg_class');
DROP TABLE testcomment;
-- Check that indisclustered updates are preserved
CREATE TABLE concur_clustered(i int);
CREATE INDEX concur_clustered_i_idx ON concur_clustered(i);
ALTER TABLE concur_clustered CLUSTER ON concur_clustered_i_idx;
REINDEX TABLE CONCURRENTLY concur_clustered;
SELECT indexrelid::regclass, indisclustered FROM pg_index
  WHERE indrelid = 'concur_clustered'::regclass;
DROP TABLE concur_clustered;
-- Check that indisreplident updates are preserved.
CREATE TABLE concur_replident(i int NOT NULL);
CREATE UNIQUE INDEX concur_replident_i_idx ON concur_replident(i);
ALTER TABLE concur_replident REPLICA IDENTITY
  USING INDEX concur_replident_i_idx;
SELECT indexrelid::regclass, indisreplident FROM pg_index
  WHERE indrelid = 'concur_replident'::regclass;
REINDEX TABLE CONCURRENTLY concur_replident;
SELECT indexrelid::regclass, indisreplident FROM pg_index
  WHERE indrelid = 'concur_replident'::regclass;
DROP TABLE concur_replident;
-- Check that opclass parameters are preserved
CREATE TABLE concur_appclass_tab(i tsvector, j tsvector, k tsvector);
CREATE INDEX concur_appclass_ind on concur_appclass_tab
  USING gist (i tsvector_ops (siglen='1000'), j tsvector_ops (siglen='500'));
CREATE INDEX concur_appclass_ind_2 on concur_appclass_tab
  USING gist (k tsvector_ops (siglen='300'), j tsvector_ops);
REINDEX TABLE CONCURRENTLY concur_appclass_tab;
\d concur_appclass_tab
DROP TABLE concur_appclass_tab;

-- Check that a function called from an index expression is not able to
-- manipulate a relation involved in the operation. This involves phase 2 of
-- REINDEX CONCURRENTLY.
CREATE TABLE concur_reindex_ddl_tab (i int);
INSERT INTO concur_reindex_ddl_tab VALUES (1);
-- Use two functions, one volatile called in a second, immutable, one.
CREATE FUNCTION concur_reindex_ddl_f() RETURNS void LANGUAGE plpgsql AS
  'begin DROP INDEX IF EXISTS public.concur_reindex_ddl_ind2; end';
CREATE FUNCTION concur_reindex_ddl_im(int) RETURNS int
  LANGUAGE plpgsql IMMUTABLE AS
  'begin perform public.concur_reindex_ddl_f(); return $1; end';
CREATE INDEX concur_reindex_ddl_ind1 ON
  concur_reindex_ddl_tab (concur_reindex_ddl_im(i));
CREATE INDEX concur_reindex_ddl_ind2 ON concur_reindex_ddl_tab (i);
REINDEX TABLE CONCURRENTLY concur_reindex_ddl_tab; -- error
REINDEX INDEX CONCURRENTLY concur_reindex_ddl_ind2; -- ok
REINDEX INDEX CONCURRENTLY concur_reindex_ddl_ind1; -- ok
REINDEX INDEX CONCURRENTLY concur_reindex_ddl_ind2; -- dropped
DROP TABLE concur_reindex_ddl_tab;
DROP FUNCTION concur_reindex_ddl_im(int);
DROP FUNCTION concur_reindex_ddl_f();
-- Same, with the function called when the index definitions are created.
-- This involves phase 1 of REINDEX CONCURRENTLY.
CREATE TABLE concur_reindex_ddl_tab (i int);
INSERT INTO concur_reindex_ddl_tab VALUES (1);
CREATE FUNCTION concur_reindex_ddl_f() RETURNS void LANGUAGE plpgsql AS
  'begin end';
CREATE FUNCTION concur_reindex_ddl_im(int) RETURNS int
  LANGUAGE plpgsql IMMUTABLE AS
  'begin perform public.concur_reindex_ddl_f(); return $1; end';
CREATE INDEX concur_reindex_ddl_ind1 ON concur_reindex_ddl_tab (i);
CREATE INDEX concur_reindex_ddl_ind2 ON
  concur_reindex_ddl_tab ((i + concur_reindex_ddl_im(0)));
CREATE OR REPLACE FUNCTION concur_reindex_ddl_f() RETURNS void
  LANGUAGE plpgsql AS
  'begin DROP INDEX public.concur_reindex_ddl_ind1; end';
REINDEX TABLE CONCURRENTLY concur_reindex_ddl_tab; -- error
SELECT c.relname, i.indisvalid FROM pg_index i
  JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid = 'concur_reindex_ddl_tab'::regclass
  ORDER BY c.relname COLLATE "C";
DROP TABLE concur_reindex_ddl_tab;
DROP FUNCTION concur_reindex_ddl_im(int);
DROP FUNCTION concur_reindex_ddl_f();

-- Partitions
-- Create some partitioned tables
CREATE TABLE concur_reindex_part (c1 int, c2 int) PARTITION BY RANGE (c1);
CREATE TABLE concur_reindex_part_0 PARTITION OF concur_reindex_part
  FOR VALUES FROM (0) TO (10) PARTITION BY list (c2);
CREATE TABLE concur_reindex_part_0_1 PARTITION OF concur_reindex_part_0
  FOR VALUES IN (1);
CREATE TABLE concur_reindex_part_0_2 PARTITION OF concur_reindex_part_0
  FOR VALUES IN (2);
-- This partitioned table will have no partitions.
CREATE TABLE concur_reindex_part_10 PARTITION OF concur_reindex_part
  FOR VALUES FROM (10) TO (20) PARTITION BY list (c2);
-- Create some partitioned indexes
CREATE INDEX concur_reindex_part_index ON ONLY concur_reindex_part (c1);
CREATE INDEX concur_reindex_part_index_0 ON ONLY concur_reindex_part_0 (c1);
ALTER INDEX concur_reindex_part_index ATTACH PARTITION concur_reindex_part_index_0;
-- This partitioned index will have no partitions.
CREATE INDEX concur_reindex_part_index_10 ON ONLY concur_reindex_part_10 (c1);
ALTER INDEX concur_reindex_part_index ATTACH PARTITION concur_reindex_part_index_10;
CREATE INDEX concur_reindex_part_index_0_1 ON ONLY concur_reindex_part_0_1 (c1);
ALTER INDEX concur_reindex_part_index_0 ATTACH PARTITION concur_reindex_part_index_0_1;
CREATE INDEX concur_reindex_part_index_0_2 ON ONLY concur_reindex_part_0_2 (c1);
ALTER INDEX concur_reindex_part_index_0 ATTACH PARTITION concur_reindex_part_index_0_2;
SELECT relid, parentrelid, level FROM pg_partition_tree('concur_reindex_part_index')
  ORDER BY relid, level;
SELECT relid, parentrelid, level FROM pg_partition_tree('concur_reindex_part_index')
  ORDER BY relid, level;
-- REINDEX should preserve dependencies of partition tree.
SELECT pg_describe_object(classid, objid, objsubid) as obj,
       pg_describe_object(refclassid,refobjid,refobjsubid) as objref,
       deptype
FROM pg_depend
WHERE classid = 'pg_class'::regclass AND
  objid in ('concur_reindex_part'::regclass,
            'concur_reindex_part_0'::regclass,
            'concur_reindex_part_0_1'::regclass,
            'concur_reindex_part_0_2'::regclass,
            'concur_reindex_part_index'::regclass,
            'concur_reindex_part_index_0'::regclass,
            'concur_reindex_part_index_0_1'::regclass,
            'concur_reindex_part_index_0_2'::regclass)
  ORDER BY 1, 2;
REINDEX INDEX CONCURRENTLY concur_reindex_part_index_0_1;
REINDEX INDEX CONCURRENTLY concur_reindex_part_index_0_2;
SELECT relid, parentrelid, level FROM pg_partition_tree('concur_reindex_part_index')
  ORDER BY relid, level;
REINDEX TABLE CONCURRENTLY concur_reindex_part_0_1;
REINDEX TABLE CONCURRENTLY concur_reindex_part_0_2;
SELECT pg_describe_object(classid, objid, objsubid) as obj,
       pg_describe_object(refclassid,refobjid,refobjsubid) as objref,
       deptype
FROM pg_depend
WHERE classid = 'pg_class'::regclass AND
  objid in ('concur_reindex_part'::regclass,
            'concur_reindex_part_0'::regclass,
            'concur_reindex_part_0_1'::regclass,
            'concur_reindex_part_0_2'::regclass,
            'concur_reindex_part_index'::regclass,
            'concur_reindex_part_index_0'::regclass,
            'concur_reindex_part_index_0_1'::regclass,
            'concur_reindex_part_index_0_2'::regclass)
  ORDER BY 1, 2;
SELECT relid, parentrelid, level FROM pg_partition_tree('concur_reindex_part_index')
  ORDER BY relid, level;

-- REINDEX for partitioned indexes
-- REINDEX TABLE fails for partitioned indexes
-- Top-most parent index
REINDEX TABLE concur_reindex_part_index; -- error
REINDEX TABLE CONCURRENTLY concur_reindex_part_index; -- error
-- Partitioned index with no leaves
REINDEX TABLE concur_reindex_part_index_10; -- error
REINDEX TABLE CONCURRENTLY concur_reindex_part_index_10; -- error
-- Cannot run in a transaction block
BEGIN;
REINDEX INDEX concur_reindex_part_index;
ROLLBACK;
-- Helper functions to track changes of relfilenodes in a partition tree.
-- Create a table tracking the relfilenode state.
CREATE OR REPLACE FUNCTION create_relfilenode_part(relname text, indname text)
  RETURNS VOID AS
  $func$
  BEGIN
  EXECUTE format('
    CREATE TABLE %I AS
      SELECT oid, relname, relfilenode, relkind, reltoastrelid
      FROM pg_class
      WHERE oid IN
         (SELECT relid FROM pg_partition_tree(''%I''));',
	 relname, indname);
  END
  $func$ LANGUAGE plpgsql;
CREATE OR REPLACE FUNCTION compare_relfilenode_part(tabname text)
  RETURNS TABLE (relname name, relkind "char", state text) AS
  $func$
  BEGIN
    RETURN QUERY EXECUTE
      format(
        'SELECT  b.relname,
                 b.relkind,
                 CASE WHEN a.relfilenode = b.relfilenode THEN ''relfilenode is unchanged''
                 ELSE ''relfilenode has changed'' END
           -- Do not join with OID here as CONCURRENTLY changes it.
           FROM %I b JOIN pg_class a ON b.relname = a.relname
           ORDER BY 1;', tabname);
  END
  $func$ LANGUAGE plpgsql;
--  Check that expected relfilenodes are changed, non-concurrent case.
SELECT create_relfilenode_part('reindex_index_status', 'concur_reindex_part_index');
REINDEX INDEX concur_reindex_part_index;
SELECT * FROM compare_relfilenode_part('reindex_index_status');
DROP TABLE reindex_index_status;
-- concurrent case.
SELECT create_relfilenode_part('reindex_index_status', 'concur_reindex_part_index');
REINDEX INDEX CONCURRENTLY concur_reindex_part_index;
SELECT * FROM compare_relfilenode_part('reindex_index_status');
DROP TABLE reindex_index_status;

-- REINDEX for partitioned tables
-- REINDEX INDEX fails for partitioned tables
-- Top-most parent
REINDEX INDEX concur_reindex_part; -- error
REINDEX INDEX CONCURRENTLY concur_reindex_part; -- error
-- Partitioned with no leaves
REINDEX INDEX concur_reindex_part_10; -- error
REINDEX INDEX CONCURRENTLY concur_reindex_part_10; -- error
-- Cannot run in a transaction block
BEGIN;
REINDEX TABLE concur_reindex_part;
ROLLBACK;
-- Check that expected relfilenodes are changed, non-concurrent case.
-- Note that the partition tree changes of the *indexes* need to be checked.
SELECT create_relfilenode_part('reindex_index_status', 'concur_reindex_part_index');
REINDEX TABLE concur_reindex_part;
SELECT * FROM compare_relfilenode_part('reindex_index_status');
DROP TABLE reindex_index_status;
-- concurrent case.
SELECT create_relfilenode_part('reindex_index_status', 'concur_reindex_part_index');
REINDEX TABLE CONCURRENTLY concur_reindex_part;
SELECT * FROM compare_relfilenode_part('reindex_index_status');
DROP TABLE reindex_index_status;

DROP FUNCTION create_relfilenode_part;
DROP FUNCTION compare_relfilenode_part;

-- Cleanup of partition tree used for REINDEX test.
DROP TABLE concur_reindex_part;

-- Check errors
-- Cannot run inside a transaction block
BEGIN;
REINDEX TABLE CONCURRENTLY concur_reindex_tab;
COMMIT;
REINDEX TABLE CONCURRENTLY pg_class; -- no catalog relation
REINDEX INDEX CONCURRENTLY pg_class_oid_index; -- no catalog index
-- These are the toast table and index of pg_database.
REINDEX TABLE CONCURRENTLY pg_toast.pg_toast_1262; -- no catalog toast table
REINDEX INDEX CONCURRENTLY pg_toast.pg_toast_1262_index; -- no catalog toast index
REINDEX SYSTEM CONCURRENTLY postgres; -- not allowed for SYSTEM
REINDEX (CONCURRENTLY) SYSTEM postgres; -- ditto
REINDEX (CONCURRENTLY) SYSTEM;  -- ditto
-- Warns about catalog relations
REINDEX SCHEMA CONCURRENTLY pg_catalog;
-- Not the current database
REINDEX DATABASE not_current_database;

-- Check the relation status, there should not be invalid indexes
\d concur_reindex_tab
DROP MATERIALIZED VIEW concur_reindex_matview;
DROP TABLE concur_reindex_tab, concur_reindex_tab2, concur_reindex_tab3;

-- Check handling of invalid indexes
CREATE TABLE concur_reindex_tab4 (c1 int);
INSERT INTO concur_reindex_tab4 VALUES (1), (1), (2);
-- This trick creates an invalid index.
CREATE UNIQUE INDEX CONCURRENTLY concur_reindex_ind5 ON concur_reindex_tab4 (c1);
-- Reindexing concurrently this index fails with the same failure.
-- The extra index created is itself invalid, and can be dropped.
REINDEX INDEX CONCURRENTLY concur_reindex_ind5;
\d concur_reindex_tab4
DROP INDEX concur_reindex_ind5_ccnew;
-- This makes the previous failure go away, so the index can become valid.
DELETE FROM concur_reindex_tab4 WHERE c1 = 1;
-- The invalid index is not processed when running REINDEX TABLE.
REINDEX TABLE CONCURRENTLY concur_reindex_tab4;
\d concur_reindex_tab4
-- But it is fixed with REINDEX INDEX.
REINDEX INDEX CONCURRENTLY concur_reindex_ind5;
\d concur_reindex_tab4
DROP TABLE concur_reindex_tab4;

-- Check handling of indexes with expressions and predicates.  The
-- definitions of the rebuilt indexes should match the original
-- definitions.
CREATE TABLE concur_exprs_tab (c1 int , c2 boolean);
INSERT INTO concur_exprs_tab (c1, c2) VALUES (1369652450, FALSE),
  (414515746, TRUE),
  (897778963, FALSE);
CREATE UNIQUE INDEX concur_exprs_index_expr
  ON concur_exprs_tab ((c1::text COLLATE "C"));
CREATE UNIQUE INDEX concur_exprs_index_pred ON concur_exprs_tab (c1)
  WHERE (c1::text > 500000000::text COLLATE "C");
CREATE UNIQUE INDEX concur_exprs_index_pred_2
  ON concur_exprs_tab ((1 / c1))
  WHERE ('-H') >= (c2::TEXT) COLLATE "C";
ALTER INDEX concur_exprs_index_expr ALTER COLUMN 1 SET STATISTICS 100;
ANALYZE concur_exprs_tab;
SELECT starelid::regclass, count(*) FROM pg_statistic WHERE starelid IN (
  'concur_exprs_index_expr'::regclass,
  'concur_exprs_index_pred'::regclass,
  'concur_exprs_index_pred_2'::regclass)
  GROUP BY starelid ORDER BY starelid::regclass::text;
SELECT pg_get_indexdef('concur_exprs_index_expr'::regclass);
SELECT pg_get_indexdef('concur_exprs_index_pred'::regclass);
SELECT pg_get_indexdef('concur_exprs_index_pred_2'::regclass);
REINDEX TABLE CONCURRENTLY concur_exprs_tab;
SELECT pg_get_indexdef('concur_exprs_index_expr'::regclass);
SELECT pg_get_indexdef('concur_exprs_index_pred'::regclass);
SELECT pg_get_indexdef('concur_exprs_index_pred_2'::regclass);
-- ALTER TABLE recreates the indexes, which should keep their collations.
ALTER TABLE concur_exprs_tab ALTER c2 TYPE TEXT;
SELECT pg_get_indexdef('concur_exprs_index_expr'::regclass);
SELECT pg_get_indexdef('concur_exprs_index_pred'::regclass);
SELECT pg_get_indexdef('concur_exprs_index_pred_2'::regclass);
-- Statistics should remain intact.
SELECT starelid::regclass, count(*) FROM pg_statistic WHERE starelid IN (
  'concur_exprs_index_expr'::regclass,
  'concur_exprs_index_pred'::regclass,
  'concur_exprs_index_pred_2'::regclass)
  GROUP BY starelid ORDER BY starelid::regclass::text;
-- attstattarget should remain intact
SELECT attrelid::regclass, attnum, attstattarget
  FROM pg_attribute WHERE attrelid IN (
    'concur_exprs_index_expr'::regclass,
    'concur_exprs_index_pred'::regclass,
    'concur_exprs_index_pred_2'::regclass)
  ORDER BY attrelid::regclass::text, attnum;
DROP TABLE concur_exprs_tab;

-- Temporary tables and on-commit actions, where CONCURRENTLY is ignored.
-- ON COMMIT PRESERVE ROWS, the default.
CREATE TEMP TABLE concur_temp_tab_1 (c1 int, c2 text)
  ON COMMIT PRESERVE ROWS;
INSERT INTO concur_temp_tab_1 VALUES (1, 'foo'), (2, 'bar');
CREATE INDEX concur_temp_ind_1 ON concur_temp_tab_1(c2);
REINDEX TABLE CONCURRENTLY concur_temp_tab_1;
REINDEX INDEX CONCURRENTLY concur_temp_ind_1;
-- Still fails in transaction blocks
BEGIN;
REINDEX INDEX CONCURRENTLY concur_temp_ind_1;
COMMIT;
-- ON COMMIT DELETE ROWS
CREATE TEMP TABLE concur_temp_tab_2 (c1 int, c2 text)
  ON COMMIT DELETE ROWS;
CREATE INDEX concur_temp_ind_2 ON concur_temp_tab_2(c2);
REINDEX TABLE CONCURRENTLY concur_temp_tab_2;
REINDEX INDEX CONCURRENTLY concur_temp_ind_2;
-- ON COMMIT DROP
BEGIN;
CREATE TEMP TABLE concur_temp_tab_3 (c1 int, c2 text)
  ON COMMIT PRESERVE ROWS;
INSERT INTO concur_temp_tab_3 VALUES (1, 'foo'), (2, 'bar');
CREATE INDEX concur_temp_ind_3 ON concur_temp_tab_3(c2);
-- Fails when running in a transaction
REINDEX INDEX CONCURRENTLY concur_temp_ind_3;
COMMIT;
-- REINDEX SCHEMA processes all temporary relations
CREATE TABLE reindex_temp_before AS
SELECT oid, relname, relfilenode, relkind, reltoastrelid
  FROM pg_class
  WHERE relname IN ('concur_temp_ind_1', 'concur_temp_ind_2');
SELECT pg_my_temp_schema()::regnamespace as temp_schema_name \gset
REINDEX SCHEMA CONCURRENTLY :temp_schema_name;
SELECT  b.relname,
        b.relkind,
        CASE WHEN a.relfilenode = b.relfilenode THEN 'relfilenode is unchanged'
        ELSE 'relfilenode has changed' END
  FROM reindex_temp_before b JOIN pg_class a ON b.oid = a.oid
  ORDER BY 1;
DROP TABLE concur_temp_tab_1, concur_temp_tab_2, reindex_temp_before;

-- No OR-clause groupings should happen, and there should be no clause
-- permutations in the filtering conditions we could see in the EXPLAIN.
EXPLAIN (COSTS OFF)
SELECT * FROM tenk1 WHERE unique1 < 1 OR hundred < 2;

-- OR clauses in the 'unique1' column are grouped, so clause permutation
-- occurs. W e can see it in the 'Recheck Cond': the second clause involving
-- the 'unique1' column goes just after the first one.
EXPLAIN (COSTS OFF)
SELECT * FROM tenk1 WHERE unique1 < 1 OR unique1 < 3 OR hundred < 2;

-- Check bitmap scan can consider similar OR arguments separately without
-- grouping them into SAOP.
CREATE TABLE bitmap_split_or (a int NOT NULL, b int NOT NULL, c int NOT NULL);
INSERT INTO bitmap_split_or (SELECT 1, 1, i FROM generate_series(1, 1000) i);
INSERT INTO bitmap_split_or (select i, 2, 2 FROM generate_series(1, 1000) i);
VACUUM ANALYZE bitmap_split_or;
CREATE INDEX t_b_partial_1_idx ON bitmap_split_or (b) WHERE a = 1;
CREATE INDEX t_b_partial_2_idx ON bitmap_split_or (b) WHERE a = 2;
EXPLAIN (COSTS OFF)
SELECT * FROM bitmap_split_or WHERE (a = 1 OR a = 2) AND b = 2;
DROP INDEX t_b_partial_1_idx;
DROP INDEX t_b_partial_2_idx;
CREATE INDEX t_a_b_idx ON bitmap_split_or (a, b);
CREATE INDEX t_b_c_idx ON bitmap_split_or (b, c);
CREATE STATISTICS t_a_b_stat (mcv) ON a, b FROM bitmap_split_or;
CREATE STATISTICS t_b_c_stat (mcv) ON b, c FROM bitmap_split_or;
ANALYZE bitmap_split_or;
EXPLAIN (COSTS OFF)
SELECT * FROM bitmap_split_or t1, bitmap_split_or t2
WHERE t1.a = t2.b OR t1.a = 2;
EXPLAIN (COSTS OFF)
SELECT * FROM bitmap_split_or WHERE a = 1 AND (b = 1 OR b = 2) AND c = 2;
DROP TABLE bitmap_split_or;

--
-- REINDEX SCHEMA
--
REINDEX SCHEMA schema_to_reindex; -- failure, schema does not exist
CREATE SCHEMA schema_to_reindex;
SET search_path = 'schema_to_reindex';
CREATE TABLE table1(col1 SERIAL PRIMARY KEY);
INSERT INTO table1 SELECT generate_series(1,400);
CREATE TABLE table2(col1 SERIAL PRIMARY KEY, col2 TEXT NOT NULL);
INSERT INTO table2 SELECT generate_series(1,400), 'abc';
CREATE INDEX ON table2(col2);
CREATE MATERIALIZED VIEW matview AS SELECT col1 FROM table2;
CREATE INDEX ON matview(col1);
CREATE VIEW view AS SELECT col2 FROM table2;
CREATE TABLE reindex_before AS
SELECT oid, relname, relfilenode, relkind, reltoastrelid
	FROM pg_class
	where relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'schema_to_reindex');
INSERT INTO reindex_before
SELECT oid, 'pg_toast_TABLE', relfilenode, relkind, reltoastrelid
FROM pg_class WHERE oid IN
	(SELECT reltoastrelid FROM reindex_before WHERE reltoastrelid > 0);
INSERT INTO reindex_before
SELECT oid, 'pg_toast_TABLE_index', relfilenode, relkind, reltoastrelid
FROM pg_class where oid in
	(select indexrelid from pg_index where indrelid in
		(select reltoastrelid from reindex_before where reltoastrelid > 0));
REINDEX SCHEMA schema_to_reindex;
CREATE TABLE reindex_after AS SELECT oid, relname, relfilenode, relkind
	FROM pg_class
	where relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'schema_to_reindex');
SELECT  b.relname,
        b.relkind,
        CASE WHEN a.relfilenode = b.relfilenode THEN 'relfilenode is unchanged'
        ELSE 'relfilenode has changed' END
  FROM reindex_before b JOIN pg_class a ON b.oid = a.oid
  ORDER BY 1;
REINDEX SCHEMA schema_to_reindex;
BEGIN;
REINDEX SCHEMA schema_to_reindex; -- failure, cannot run in a transaction
END;

-- concurrently
REINDEX SCHEMA CONCURRENTLY schema_to_reindex;

-- Failure for unauthorized user
CREATE ROLE regress_reindexuser NOLOGIN;
SET SESSION ROLE regress_reindexuser;
REINDEX SCHEMA schema_to_reindex;
-- Permission failures with toast tables and indexes (pg_authid here)
RESET ROLE;
GRANT USAGE ON SCHEMA pg_toast TO regress_reindexuser;
SET SESSION ROLE regress_reindexuser;
REINDEX TABLE pg_toast.pg_toast_1262;
REINDEX INDEX pg_toast.pg_toast_1262_index;

-- Clean up
RESET ROLE;
REVOKE USAGE ON SCHEMA pg_toast FROM regress_reindexuser;
DROP ROLE regress_reindexuser;
DROP SCHEMA schema_to_reindex CASCADE;

--
-- CREATE INDEX ... WITH NO DATA
--

RESET search_path;

CREATE TABLE nodata_tab (a int, b text);
INSERT INTO nodata_tab SELECT g, g::text FROM generate_series(1, 1000) g;

CREATE INDEX nodata_idx ON nodata_tab (a) WITH NO DATA;

-- live, but neither ready nor valid, and flagged as deliberately empty
SELECT indisnodata, indisvalid, indisready, indislive
  FROM pg_index WHERE indexrelid = 'nodata_idx'::regclass;

-- no build happened, so no storage was consumed
SELECT pg_relation_size('nodata_idx');

-- the planner ignores it, even when told not to seqscan
EXPLAIN (COSTS OFF) SELECT * FROM nodata_tab WHERE a = 42;
SET enable_seqscan = off;
EXPLAIN (COSTS OFF) SELECT * FROM nodata_tab WHERE a = 42;
RESET enable_seqscan;

-- DML during the gap succeeds and does not maintain the index
INSERT INTO nodata_tab VALUES (1001, '1001');
UPDATE nodata_tab SET a = -1 WHERE a = 500;
DELETE FROM nodata_tab WHERE a = 600;
SELECT pg_relation_size('nodata_idx');

-- a unique index WITH NO DATA enforces nothing at all: duplicates are admitted
CREATE UNIQUE INDEX nodata_uidx ON nodata_tab (b) WITH NO DATA;
INSERT INTO nodata_tab VALUES (2, '2');
SELECT count(*) FROM nodata_tab WHERE b = '2';

-- so ON CONFLICT cannot infer it ...
INSERT INTO nodata_tab VALUES (3, '3') ON CONFLICT (b) DO NOTHING;

-- ... and it cannot be promoted to a constraint (pre-existing indisvalid guard)
ALTER TABLE nodata_tab ADD CONSTRAINT nodata_b_key UNIQUE USING INDEX nodata_uidx;

-- the clause combines with the rest of CREATE INDEX's tail
CREATE INDEX nodata_partial_idx ON nodata_tab USING btree (a)
    WITH (fillfactor = 70) WHERE a > 5 WITH NO DATA;
SELECT indisnodata FROM pg_index
  WHERE indexrelid = 'nodata_partial_idx'::regclass;

-- the scanner's WITH -> WITH_LA_NO conversion must not disturb DATA or NO used
-- as identifiers, including alongside the clause itself
CREATE TABLE data (no int);
CREATE INDEX data_idx ON data USING btree (no)
    WITH (fillfactor = 70) WITH NO DATA;
SELECT indisnodata FROM pg_index WHERE indexrelid = 'data_idx'::regclass;
WITH data AS (SELECT 1 AS no) SELECT no FROM data;
WITH no AS (SELECT 1 AS data) SELECT data FROM no;
DROP TABLE data;

-- pg_get_indexdef reports the state, with the clause last as the grammar
-- puts it
SELECT pg_get_indexdef('nodata_partial_idx'::regclass);

-- CONCURRENTLY and WITH NO DATA are contradictory
CREATE INDEX CONCURRENTLY nodata_conc_idx ON nodata_tab (a) WITH NO DATA;
-- likewise on a temporary table, where CONCURRENTLY is silently downgraded
CREATE TEMP TABLE nodata_temp (a int);
CREATE INDEX CONCURRENTLY nodata_temp_idx ON nodata_temp (a) WITH NO DATA;
DROP TABLE nodata_temp;

-- accepted on a partitioned table, where it defers the build of every
-- partition's index.  The partitioned indexes are marked too, though they have
-- no storage to leave unbuilt: there the flag records that the tree was
-- declared deferred, which is what a partition arriving later consults.  They
-- are invalid until their partitions' indexes are populated, as any
-- partitioned index is.
CREATE TABLE nodata_part (a int) PARTITION BY RANGE (a);
CREATE TABLE nodata_part_1 PARTITION OF nodata_part
  FOR VALUES FROM (1) TO (10) PARTITION BY RANGE (a);
CREATE TABLE nodata_part_11 PARTITION OF nodata_part_1 FOR VALUES FROM (1) TO (10);
CREATE TABLE nodata_part_2 PARTITION OF nodata_part FOR VALUES FROM (10) TO (20);
INSERT INTO nodata_part SELECT generate_series(1, 19);
CREATE INDEX nodata_part_idx ON nodata_part (a) WITH NO DATA;
SELECT c.relname, c.relkind, i.indisnodata, i.indisvalid,
       pg_relation_size(i.indexrelid) AS size
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid IN ('nodata_part'::regclass, 'nodata_part_1'::regclass,
                       'nodata_part_11'::regclass, 'nodata_part_2'::regclass)
  ORDER BY 1;
-- naming the partitioned index populates every partition's index, and ends the
-- deferred state at every level: naming it is the explicit conversion the
-- clause waits for.  Validity is a separate question, recomputed only by the
-- commands that recompute it for any other partitioned index.
REINDEX INDEX nodata_part_idx;
SELECT c.relname, c.relkind, i.indisnodata, i.indisvalid
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid IN ('nodata_part'::regclass, 'nodata_part_1'::regclass,
                       'nodata_part_11'::regclass, 'nodata_part_2'::regclass)
  ORDER BY 1;
DROP TABLE nodata_part;

-- A partition arriving under a deferred index inherits the state rather than
-- being built, whether it is attached or created in place.  The partitioned
-- index carries indisnodata for exactly this purpose: it has no storage of its
-- own, so the flag records that the tree was declared deferred.
CREATE TABLE nodata_inh (a int) PARTITION BY RANGE (a);
CREATE TABLE nodata_inh_0 PARTITION OF nodata_inh FOR VALUES FROM (0) TO (10);
CREATE INDEX nodata_inh_idx ON nodata_inh (a) WITH NO DATA;
-- attached, with no index of its own
CREATE TABLE nodata_inh_1 (a int);
INSERT INTO nodata_inh_1 SELECT generate_series(10, 19);
ALTER TABLE nodata_inh ATTACH PARTITION nodata_inh_1 FOR VALUES FROM (10) TO (20);
-- created in place
CREATE TABLE nodata_inh_2 PARTITION OF nodata_inh FOR VALUES FROM (20) TO (30);
SELECT c.relname, c.relkind, i.indisnodata, i.indisvalid,
       pg_relation_size(i.indexrelid) AS size
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid IN ('nodata_inh'::regclass, 'nodata_inh_0'::regclass,
                       'nodata_inh_1'::regclass, 'nodata_inh_2'::regclass)
  ORDER BY 1;
-- the definition reports it, as for any other no-data index
SELECT pg_get_indexdef('nodata_inh_idx'::regclass);
-- a REINDEX naming the index clears the flag at every level; validity is a
-- separate question, recomputed here by the ATTACH that follows
REINDEX INDEX nodata_inh_idx;
ALTER INDEX nodata_inh_idx ATTACH PARTITION nodata_inh_0_a_idx;
SELECT c.relname, i.indisnodata, i.indisvalid
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid = 'nodata_inh'::regclass;
SELECT pg_get_indexdef('nodata_inh_idx'::regclass);
-- a partition attached afterwards is built, the tree no longer being deferred
CREATE TABLE nodata_inh_3 (a int);
ALTER TABLE nodata_inh ATTACH PARTITION nodata_inh_3 FOR VALUES FROM (30) TO (40);
SELECT c.relname, i.indisnodata, i.indisvalid
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid = 'nodata_inh_3'::regclass;
DROP TABLE nodata_inh;

-- Nothing ends the deferred state as a side effect.  Attaching the last
-- partition's index makes every partition valid, which would otherwise
-- validate the tree and clear the flag -- leaving whether a tree stayed
-- deferred to depend on the order partitions arrived in, and a tree restored
-- from a dump differing from the one dumped, since pg_dump attaches the
-- partition indexes after creating the parent.
CREATE TABLE nodata_keep (a int) PARTITION BY RANGE (a);
CREATE TABLE nodata_keep_0 PARTITION OF nodata_keep FOR VALUES FROM (0) TO (10);
INSERT INTO nodata_keep SELECT generate_series(0, 9);
CREATE INDEX nodata_keep_idx ON nodata_keep (a) WITH NO DATA;
REINDEX INDEX nodata_keep_0_a_idx;
ALTER INDEX nodata_keep_idx ATTACH PARTITION nodata_keep_0_a_idx;
SELECT c.relname, i.indisnodata, i.indisvalid
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid = 'nodata_keep'::regclass;
-- so a partition arriving now still inherits the deferral
CREATE TABLE nodata_keep_1 (a int);
INSERT INTO nodata_keep_1 SELECT generate_series(10, 19);
ALTER TABLE nodata_keep ATTACH PARTITION nodata_keep_1 FOR VALUES FROM (10) TO (20);
SELECT c.relname, i.indisnodata, i.indisvalid,
       pg_relation_size(i.indexrelid) AS size
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid = 'nodata_keep_1'::regclass;
-- naming the index is what ends it; validity is then recomputed as usual
REINDEX INDEX nodata_keep_idx;
SELECT c.relname, i.indisnodata, i.indisvalid
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid = 'nodata_keep'::regclass;
ALTER INDEX nodata_keep_idx ATTACH PARTITION nodata_keep_0_a_idx;
SELECT c.relname, i.indisnodata, i.indisvalid
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid = 'nodata_keep'::regclass;
DROP TABLE nodata_keep;

-- ON ONLY defers the partitioned index alone, creating no partition indexes;
-- this is the form pg_dump emits, since a partitioned index is always dumped
-- ON ONLY with the partitions attached afterwards
CREATE TABLE nodata_only (a int) PARTITION BY RANGE (a);
CREATE TABLE nodata_only_0 PARTITION OF nodata_only FOR VALUES FROM (0) TO (10);
CREATE INDEX nodata_only_idx ON ONLY nodata_only (a) WITH NO DATA;
SELECT c.relname, i.indisnodata, i.indisvalid
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid IN ('nodata_only'::regclass, 'nodata_only_0'::regclass)
  ORDER BY 1;
DROP TABLE nodata_only;

-- Recursion attaches an equivalent existing index where it finds one rather
-- than creating another, so a tree whose partitions are all already indexed
-- has no build to defer at this moment.  The index is still marked, and still
-- awaits an explicit validation: the clause declares what the tree is for from
-- here on, which is not answerable from what happens to be attached when the
-- command runs.  Deciding it was a no-op would make the state depend on that
-- accident of timing, and would grant a validity the user did not ask for.
CREATE TABLE nodata_match (a int) PARTITION BY RANGE (a);
CREATE TABLE nodata_match_0 PARTITION OF nodata_match FOR VALUES FROM (0) TO (10);
CREATE INDEX nodata_match_0_a ON nodata_match_0 (a);
CREATE INDEX nodata_match_idx ON nodata_match (a) WITH NO DATA;
SELECT c.relname, i.indisnodata, i.indisvalid
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid IN ('nodata_match'::regclass, 'nodata_match_0'::regclass)
  ORDER BY 1;
-- the partition keeps the index it arrived with, untouched
SELECT pg_relation_size('nodata_match_0_a'::regclass) > 0 AS populated;
-- and a partition attached meanwhile inherits the deferral, as under any other
-- index still awaiting one
CREATE TABLE nodata_match_1 (a int);
INSERT INTO nodata_match_1 SELECT generate_series(10, 19);
ALTER TABLE nodata_match ATTACH PARTITION nodata_match_1 FOR VALUES FROM (10) TO (20);
SELECT c.relname, i.indisnodata, i.indisvalid,
       pg_relation_size(i.indexrelid) AS size
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid = 'nodata_match_1'::regclass;
DROP TABLE nodata_match;

-- rejected on system catalogs, whose scans do not consult indisvalid
SET allow_system_table_mods = on;
CREATE INDEX ON pg_class (relname) WITH NO DATA;
RESET allow_system_table_mods;

-- WITH DATA is not accepted here, unlike CREATE TABLE AS (see gram.y)
CREATE INDEX nodata_withdata_idx ON nodata_tab (a) WITH DATA;

-- Only a command that names a no-data index populates it.  Table rewrites
-- give it fresh, correctly-persisted storage and stop there, silently.
CREATE INDEX nodata_ok_idx ON nodata_tab (a);
VACUUM FULL nodata_tab;
CLUSTER nodata_tab USING nodata_ok_idx;
TRUNCATE nodata_tab;
SELECT indexrelid::regclass, indisnodata, indisvalid, indisready
  FROM pg_index WHERE indrelid = 'nodata_tab'::regclass ORDER BY 1;

-- TRUNCATE of a table created in the same transaction takes a different
-- route, through RelationTruncateIndexes(), which rebuilds every index in
-- place rather than through reindex_relation().  The no-data index is built
-- empty there and its flags are left alone.
BEGIN;
CREATE TABLE nodata_trunc (a int);
INSERT INTO nodata_trunc SELECT generate_series(1, 100);
CREATE INDEX nodata_trunc_idx ON nodata_trunc (a) WITH NO DATA;
TRUNCATE nodata_trunc;
SELECT indisnodata, indisvalid, indisready FROM pg_index
  WHERE indexrelid = 'nodata_trunc_idx'::regclass;
COMMIT;
INSERT INTO nodata_trunc SELECT generate_series(1, 100);
REINDEX INDEX nodata_trunc_idx;
SELECT indisnodata, indisvalid, indisready FROM pg_index
  WHERE indexrelid = 'nodata_trunc_idx'::regclass;
DROP TABLE nodata_trunc;

-- but a bulk REINDEX says so, since the user did ask for a reindex
REINDEX TABLE nodata_tab;
REINDEX TABLE CONCURRENTLY nodata_tab;
SELECT indexrelid::regclass, indisnodata FROM pg_index
  WHERE indrelid = 'nodata_tab'::regclass ORDER BY 1;

-- REINDEX SCHEMA reaches reindex_relation() by a different route, so check it
-- warns and skips too.  (REINDEX DATABASE shares that route, but reindexing
-- the whole regression database is not something to do from here.)
CREATE SCHEMA nodata_schema;
CREATE TABLE nodata_schema.tab (a int);
INSERT INTO nodata_schema.tab SELECT generate_series(1, 100);
CREATE INDEX tab_nodata ON nodata_schema.tab (a) WITH NO DATA;
REINDEX SCHEMA nodata_schema;
REINDEX SCHEMA CONCURRENTLY nodata_schema;
SELECT indexrelid::regclass, indisnodata, indisvalid, indisready
  FROM pg_index WHERE indrelid = 'nodata_schema.tab'::regclass;
DROP SCHEMA nodata_schema CASCADE;

-- ALTER TABLE ... ALTER COLUMN TYPE must not complete it, on either branch.
-- varchar(10) -> varchar(20) reuses the storage; int -> bigint rewrites.
CREATE TABLE nodata_alter (a int, b varchar(10));
CREATE INDEX nodata_alter_a ON nodata_alter (a) WITH NO DATA;
CREATE INDEX nodata_alter_b ON nodata_alter (b) WITH NO DATA;
ALTER TABLE nodata_alter ALTER COLUMN b TYPE varchar(20);
SELECT indexrelid::regclass, indisnodata, indisvalid, indisready
  FROM pg_index WHERE indrelid = 'nodata_alter'::regclass ORDER BY 1;
ALTER TABLE nodata_alter ALTER COLUMN a TYPE bigint;
SELECT indexrelid::regclass, indisnodata, indisvalid, indisready,
       pg_relation_size(indexrelid) AS size
  FROM pg_index WHERE indrelid = 'nodata_alter'::regclass ORDER BY 1;

-- A rewrite rebuilds every index on the table, not just those on the column
-- being altered, so a no-data index has to survive one it has nothing to do
-- with.  The ordinary index alongside it is what shows the rewrite happened.
CREATE TABLE nodata_unrel (a int, b text, c int);
CREATE INDEX nodata_unrel_a ON nodata_unrel (a) WITH NO DATA;
CREATE INDEX nodata_unrel_c ON nodata_unrel (c);
ALTER TABLE nodata_unrel ALTER COLUMN b TYPE varchar(100);
SELECT indexrelid::regclass, indisnodata, indisvalid, indisready,
       pg_relation_size(indexrelid) AS size
  FROM pg_index WHERE indrelid = 'nodata_unrel'::regclass ORDER BY 1;
DROP TABLE nodata_unrel;

-- index persistence must still track the heap's across SET UNLOGGED/LOGGED
ALTER TABLE nodata_alter SET UNLOGGED;
SELECT relname, relpersistence FROM pg_class
  WHERE relname LIKE 'nodata_alter%' ORDER BY 1;
ALTER TABLE nodata_alter SET LOGGED;
SELECT relname, relpersistence FROM pg_class
  WHERE relname LIKE 'nodata_alter%' ORDER BY 1;
DROP TABLE nodata_alter;

-- A no-data index holds no entries and is not maintained, so an update cannot
-- make it inconsistent and it must not cost HOT updates on its columns.  Since
-- deferring the build is often meant to keep a busy period cheap, blocking HOT
-- would charge much of the price the deferral was avoiding, and would buy
-- nothing: there is nothing in the index to keep in step with the heap.
CREATE TABLE nodata_hot (a int, b int) WITH (fillfactor = 50);
INSERT INTO nodata_hot SELECT g, g FROM generate_series(1, 200) g;
VACUUM nodata_hot;
CREATE INDEX nodata_hot_a ON nodata_hot (a) WITH NO DATA;
SELECT pg_stat_get_tuples_hot_updated('nodata_hot'::regclass) AS hot_before \gset
UPDATE nodata_hot SET a = a + 1;
SELECT pg_stat_force_next_flush();
SELECT pg_stat_get_tuples_hot_updated('nodata_hot'::regclass) - :hot_before
         AS hot_while_deferred;
-- once populated it blocks HOT, exactly as an ordinary index on that column
REINDEX INDEX nodata_hot_a;
SELECT pg_stat_get_tuples_hot_updated('nodata_hot'::regclass) AS hot_before \gset
UPDATE nodata_hot SET a = a + 1;
SELECT pg_stat_force_next_flush();
SELECT pg_stat_get_tuples_hot_updated('nodata_hot'::regclass) - :hot_before
         AS hot_once_populated;
DROP TABLE nodata_hot;

-- ALTER TABLE ... ATTACH PARTITION adopts a matching no-data index when the
-- index it would attach to is itself already invalid: nothing is demoted, and
-- the build the user arranged to avoid does not happen.
CREATE TABLE nodata_parted (a int) PARTITION BY RANGE (a);
CREATE TABLE nodata_part0 PARTITION OF nodata_parted FOR VALUES FROM (0) TO (100);
CREATE INDEX nodata_parted_idx ON ONLY nodata_parted (a);
CREATE TABLE nodata_part1 (a int);
CREATE INDEX nodata_part1_idx ON nodata_part1 (a) WITH NO DATA;
ALTER TABLE nodata_parted ATTACH PARTITION nodata_part1 FOR VALUES FROM (100) TO (200);
SELECT c.relname, i.indisnodata, i.indisvalid, c.relispartition,
       pg_relation_size(i.indexrelid) AS size
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid IN ('nodata_parted'::regclass, 'nodata_part0'::regclass,
                       'nodata_part1'::regclass) ORDER BY 1;
DROP TABLE nodata_parted;

-- but not when that index is valid, since attaching would invalidate it and
-- building a duplicate would perform the very build being deferred
CREATE TABLE nodata_parted (a int) PARTITION BY RANGE (a);
CREATE TABLE nodata_part0 PARTITION OF nodata_parted FOR VALUES FROM (0) TO (100);
CREATE INDEX nodata_parted_idx ON nodata_parted (a);
CREATE TABLE nodata_part1 (a int);
CREATE INDEX nodata_part1_idx ON nodata_part1 (a) WITH NO DATA;
ALTER TABLE nodata_parted ATTACH PARTITION nodata_part1 FOR VALUES FROM (100) TO (200);
-- populating it resolves the matter
REINDEX INDEX nodata_part1_idx;
ALTER TABLE nodata_parted ATTACH PARTITION nodata_part1 FOR VALUES FROM (100) TO (200);
SELECT c.relname, i.indisnodata, i.indisvalid, c.relispartition
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid IN ('nodata_parted'::regclass, 'nodata_part0'::regclass,
                       'nodata_part1'::regclass) ORDER BY 1;
DROP TABLE nodata_parted;

-- a no-data index that does not match the parent index is not evidence of
-- anything, and does not stand in the way
CREATE TABLE nodata_parted (a int, b int) PARTITION BY RANGE (a);
CREATE TABLE nodata_part0 PARTITION OF nodata_parted FOR VALUES FROM (0) TO (100);
CREATE INDEX nodata_parted_idx ON nodata_parted (a);
CREATE TABLE nodata_part1 (a int, b int);
CREATE INDEX nodata_part1_other ON nodata_part1 (b) WITH NO DATA;
ALTER TABLE nodata_parted ATTACH PARTITION nodata_part1 FOR VALUES FROM (100) TO (200);
SELECT c.relname, i.indisnodata, i.indisvalid, c.relispartition
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE i.indrelid IN ('nodata_parted'::regclass, 'nodata_part0'::regclass,
                       'nodata_part1'::regclass) ORDER BY 1;
DROP TABLE nodata_parted;

-- ALTER INDEX ... ATTACH PARTITION does allow it, leaving the parent invalid
CREATE TABLE nodata_parted2 (a int) PARTITION BY RANGE (a);
CREATE TABLE nodata_part2 PARTITION OF nodata_parted2 FOR VALUES FROM (0) TO (100);
CREATE INDEX nodata_part2_idx ON nodata_part2 (a) WITH NO DATA;
CREATE INDEX nodata_parted2_idx ON ONLY nodata_parted2 (a);
ALTER INDEX nodata_parted2_idx ATTACH PARTITION nodata_part2_idx;
SELECT c.relname, i.indisnodata, i.indisvalid
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
  WHERE c.relname IN ('nodata_parted2_idx', 'nodata_part2_idx') ORDER BY 1;
DROP TABLE nodata_parted2;

-- A REINDEX naming the index is how a no-data index is meant to be populated.
CREATE TABLE nodata_done (a int, b text);
INSERT INTO nodata_done SELECT g, g::text FROM generate_series(1, 1000) g;
CREATE INDEX nodata_done_plain ON nodata_done (a) WITH NO DATA;
CREATE INDEX nodata_done_conc ON nodata_done (b) WITH NO DATA;
REINDEX INDEX nodata_done_plain;
REINDEX INDEX CONCURRENTLY nodata_done_conc;
SELECT indexrelid::regclass, indisnodata, indisvalid, indisready
  FROM pg_index WHERE indrelid = 'nodata_done'::regclass ORDER BY 1;
-- the definition stops reporting the state along with the catalog flag
SELECT pg_get_indexdef('nodata_done_plain'::regclass);
-- and the planner now uses it
SET enable_seqscan = off;
EXPLAIN (COSTS OFF) SELECT * FROM nodata_done WHERE a = 42;
RESET enable_seqscan;

-- The governing principle: once populated, an index created WITH NO DATA must
-- be indistinguishable in pg_index from one created normally.  Compare every
-- column except the two OIDs, which necessarily differ.
CREATE TABLE nodata_same1 (a int, b text);
CREATE TABLE nodata_same2 (a int, b text);
CREATE UNIQUE INDEX nodata_same1_idx ON nodata_same1 (a) INCLUDE (b);
CREATE UNIQUE INDEX nodata_same2_idx ON nodata_same2 (a) INCLUDE (b) WITH NO DATA;
REINDEX INDEX nodata_same2_idx;
SELECT (SELECT ROW(indnatts, indnkeyatts, indisunique, indnullsnotdistinct,
                   indisprimary, indisexclusion, indimmediate, indisclustered,
                   indisvalid, indcheckxmin, indisready, indislive,
                   indisreplident, indisnodata, indkey::text,
                   indcollation::text, indclass::text, indoption::text,
                   indexprs::text, indpred::text)
          FROM pg_index WHERE indexrelid = 'nodata_same1_idx'::regclass)
     = (SELECT ROW(indnatts, indnkeyatts, indisunique, indnullsnotdistinct,
                   indisprimary, indisexclusion, indimmediate, indisclustered,
                   indisvalid, indcheckxmin, indisready, indislive,
                   indisreplident, indisnodata, indkey::text,
                   indcollation::text, indclass::text, indoption::text,
                   indexprs::text, indpred::text)
          FROM pg_index WHERE indexrelid = 'nodata_same2_idx'::regclass)
    AS pg_index_rows_identical;
DROP TABLE nodata_same1, nodata_same2;

-- The same principle on a partitioned tree, which reaches the populated state
-- by a different route: REINDEX INDEX populates the leaves, and re-attaching an
-- already-attached child re-runs the check that makes the parent valid.  A
-- partitioned index has no storage of its own, so indisready is true from the
-- start and the deferral must leave no trace once both steps have run.
-- pg_dump depends on that: it selects on indisready, so a partitioned index
-- left unready would be silently omitted from the dump.  The tree is left
-- behind for pg_upgrade's regression fixture to carry.
CREATE TABLE nodata_psame (a int, b text) PARTITION BY RANGE (a);
CREATE TABLE nodata_psame1 PARTITION OF nodata_psame FOR VALUES FROM (0) TO (100);
INSERT INTO nodata_psame SELECT g, g::text FROM generate_series(0, 99) g;
CREATE UNIQUE INDEX nodata_psame_idx ON nodata_psame (a) INCLUDE (b) WITH NO DATA;
SELECT c.relname, i.indisready, i.indisvalid, i.indisnodata FROM pg_index i
  JOIN pg_class c ON c.oid = i.indexrelid
  WHERE c.relname LIKE 'nodata_psame%' ORDER BY 1;
REINDEX INDEX nodata_psame_idx;
SELECT format('ALTER INDEX nodata_psame_idx ATTACH PARTITION %s',
              inh.inhrelid::regclass)
  FROM pg_inherits inh WHERE inh.inhparent = 'nodata_psame_idx'::regclass \gexec
-- The control is the same tree built without the clause.
CREATE TABLE nodata_pctl (a int, b text) PARTITION BY RANGE (a);
CREATE TABLE nodata_pctl1 PARTITION OF nodata_pctl FOR VALUES FROM (0) TO (100);
INSERT INTO nodata_pctl SELECT g, g::text FROM generate_series(0, 99) g;
CREATE UNIQUE INDEX nodata_pctl_idx ON nodata_pctl (a) INCLUDE (b);
SELECT (SELECT ROW(indnatts, indnkeyatts, indisunique, indnullsnotdistinct,
                   indisprimary, indisexclusion, indimmediate, indisclustered,
                   indisvalid, indcheckxmin, indisready, indislive,
                   indisreplident, indisnodata, indkey::text,
                   indcollation::text, indclass::text, indoption::text,
                   indexprs::text, indpred::text)
          FROM pg_index WHERE indexrelid = 'nodata_pctl_idx'::regclass)
     = (SELECT ROW(indnatts, indnkeyatts, indisunique, indnullsnotdistinct,
                   indisprimary, indisexclusion, indimmediate, indisclustered,
                   indisvalid, indcheckxmin, indisready, indislive,
                   indisreplident, indisnodata, indkey::text,
                   indcollation::text, indclass::text, indoption::text,
                   indexprs::text, indpred::text)
          FROM pg_index WHERE indexrelid = 'nodata_psame_idx'::regclass)
    AS pg_index_rows_identical;
DROP TABLE nodata_pctl;

-- A duplicate admitted during the gap makes the completing REINDEX fail
-- loudly; the index stays no data, so the failure is retryable and nothing is
-- silently corrupted.
CREATE TABLE nodata_dup (a int);
INSERT INTO nodata_dup VALUES (1), (1);
CREATE UNIQUE INDEX nodata_dup_idx ON nodata_dup (a) WITH NO DATA;
REINDEX INDEX nodata_dup_idx;
SELECT indisnodata, indisvalid, indisready FROM pg_index
  WHERE indexrelid = 'nodata_dup_idx'::regclass;
DELETE FROM nodata_dup WHERE ctid = (SELECT max(ctid) FROM nodata_dup);
REINDEX INDEX nodata_dup_idx;
SELECT indisnodata, indisvalid, indisready FROM pg_index
  WHERE indexrelid = 'nodata_dup_idx'::regclass;
DROP TABLE nodata_dup;

-- REINDEX INDEX on a partitioned index fans out to the leaves and populates
-- them.  This guards the placement of the reindex_relation() skip: naming a
-- partitioned index names its leaves.
CREATE TABLE nodata_fan (a int) PARTITION BY RANGE (a);
CREATE TABLE nodata_fan1 PARTITION OF nodata_fan FOR VALUES FROM (0) TO (100);
INSERT INTO nodata_fan SELECT generate_series(0, 99);
CREATE INDEX nodata_fan1_idx ON nodata_fan1 (a) WITH NO DATA;
CREATE INDEX nodata_fan_idx ON ONLY nodata_fan (a);
ALTER INDEX nodata_fan_idx ATTACH PARTITION nodata_fan1_idx;
SELECT c.relname, i.indisnodata, i.indisvalid FROM pg_index i
  JOIN pg_class c ON c.oid = i.indexrelid
  WHERE c.relname IN ('nodata_fan_idx', 'nodata_fan1_idx') ORDER BY 1;
-- The leaf is populated, but the parent stays invalid: nothing re-counts valid
-- children after a REINDEX.  Re-issuing ALTER INDEX ... ATTACH PARTITION on the
-- already-attached child is the documented way to re-run that check.
REINDEX INDEX nodata_fan_idx;
SELECT c.relname, i.indisnodata, i.indisvalid FROM pg_index i
  JOIN pg_class c ON c.oid = i.indexrelid
  WHERE c.relname IN ('nodata_fan_idx', 'nodata_fan1_idx') ORDER BY 1;
ALTER INDEX nodata_fan_idx ATTACH PARTITION nodata_fan1_idx;
SELECT c.relname, i.indisnodata, i.indisvalid FROM pg_index i
  JOIN pg_class c ON c.oid = i.indexrelid
  WHERE c.relname IN ('nodata_fan_idx', 'nodata_fan1_idx') ORDER BY 1;
DROP TABLE nodata_fan;

-- Populating the leaf index before attaching it avoids that second step
-- entirely, since the attach itself performs the validation.
CREATE TABLE nodata_fan2 (a int) PARTITION BY RANGE (a);
CREATE TABLE nodata_fan2a PARTITION OF nodata_fan2 FOR VALUES FROM (0) TO (100);
INSERT INTO nodata_fan2 SELECT generate_series(0, 99);
CREATE INDEX nodata_fan2a_idx ON nodata_fan2a (a) WITH NO DATA;
CREATE INDEX nodata_fan2_idx ON ONLY nodata_fan2 (a);
REINDEX INDEX nodata_fan2a_idx;
ALTER INDEX nodata_fan2_idx ATTACH PARTITION nodata_fan2a_idx;
SELECT c.relname, i.indisnodata, i.indisvalid FROM pg_index i
  JOIN pg_class c ON c.oid = i.indexrelid
  WHERE c.relname IN ('nodata_fan2_idx', 'nodata_fan2a_idx') ORDER BY 1;
DROP TABLE nodata_fan2;

-- Completion is reachable by a MAINTAIN role that owns nothing: REINDEX is
-- covered by MAINTAIN, while CREATE INDEX and DROP INDEX are not.  This
-- privilege split is one of the two reasons the feature exists.
CREATE ROLE regress_nodata_maint;
CREATE TABLE nodata_priv (a int);
INSERT INTO nodata_priv SELECT generate_series(1, 100);
CREATE INDEX nodata_priv_idx ON nodata_priv (a) WITH NO DATA;
GRANT MAINTAIN ON nodata_priv TO regress_nodata_maint;
SET SESSION AUTHORIZATION regress_nodata_maint;
CREATE INDEX nodata_priv_idx2 ON nodata_priv (a) WITH NO DATA;  -- fails
DROP INDEX nodata_priv_idx;                                      -- fails
REINDEX INDEX nodata_priv_idx;                                   -- succeeds
RESET SESSION AUTHORIZATION;
SELECT indisnodata, indisvalid, indisready FROM pg_index
  WHERE indexrelid = 'nodata_priv_idx'::regclass;
DROP TABLE nodata_priv;
DROP ROLE regress_nodata_maint;

-- A no-data index can be made the replica identity: the setting is recorded
-- and takes effect once the index is populated, since RelationGetIndexList()
-- will not use an index that is not yet valid.
CREATE TABLE nodata_ri (a int NOT NULL);
INSERT INTO nodata_ri SELECT generate_series(1, 100);
CREATE UNIQUE INDEX nodata_ri_idx ON nodata_ri (a) WITH NO DATA;
ALTER TABLE nodata_ri REPLICA IDENTITY USING INDEX nodata_ri_idx;
SELECT relreplident FROM pg_class WHERE oid = 'nodata_ri'::regclass;
SELECT pg_get_replica_identity_index('nodata_ri'::regclass) AS in_use;
\d nodata_ri
REINDEX INDEX nodata_ri_idx;
SELECT pg_get_replica_identity_index('nodata_ri'::regclass) AS in_use;
\d nodata_ri
DROP TABLE nodata_ri;

-- psql renders the no-data state instead of INVALID, since a no-data index is
-- invalid but is not a crashed CREATE INDEX CONCURRENTLY.
CREATE TABLE nodata_psql (a int, b text);
CREATE INDEX nodata_psql_idx ON nodata_psql (a) WITH NO DATA;
CREATE UNIQUE INDEX nodata_psql_uidx ON nodata_psql (b) WITH NO DATA;
CREATE INDEX nodata_psql_ok ON nodata_psql (a);
\d nodata_psql
\d nodata_psql_idx
\d nodata_psql_uidx
-- and stops rendering it once the index is populated
REINDEX INDEX nodata_psql_idx;
\d nodata_psql_idx
DROP TABLE nodata_psql;
