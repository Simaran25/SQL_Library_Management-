

-- LIBRARY MANAGEMENT SYSTEM


CREATE DATABASE IF NOT EXISTS library_management_dummy;
USE library_management_dummy;

-- WARNING: Uncomment only if you want to reset the tables.
-- DROP TABLE IF EXISTS book_issues;
-- DROP TABLE IF EXISTS members;
-- DROP TABLE IF EXISTS books;


-- 1. BOOKS TABLE


CREATE TABLE IF NOT EXISTS books1 (
    book_id INT PRIMARY KEY AUTO_INCREMENT,
    title VARCHAR(100) NOT NULL,
    author VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL,
    total_copies INT NOT NULL,
    available_copies INT NOT NULL,

    CONSTRAINT chk_total_copies
        CHECK (total_copies >= 0),

    CONSTRAINT chk_available_copies
        CHECK (
            available_copies >= 0
            AND available_copies <= total_copies
        )
);


-- 2. MEMBERS TABLE


CREATE TABLE IF NOT EXISTS members1 (
    member_id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    join_date DATE NOT NULL,
    status ENUM('active', 'inactive')
        NOT NULL DEFAULT 'active'
);


-- 3. BOOK ISSUES TABLE


CREATE TABLE IF NOT EXISTS book_issues1 (
    issue_id INT PRIMARY KEY AUTO_INCREMENT,
    book_id INT NOT NULL,
    member_id INT NOT NULL,
    issue_date DATE NOT NULL,
    due_date DATE NOT NULL,
    return_date DATE DEFAULT NULL,

    CONSTRAINT fk_issue_book
        FOREIGN KEY (book_id)
        REFERENCES books1(book_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_issue_member
        FOREIGN KEY (member_id)
        REFERENCES members1(member_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT chk_due_date
        CHECK (due_date >= issue_date),

    CONSTRAINT chk_return_date
        CHECK (
            return_date IS NULL
            OR return_date >= issue_date
        )
);


-- SAMPLE BOOK DATA


INSERT INTO books1
(title, author, category, total_copies, available_copies)
VALUES
('The Alchemist', 'Paulo Coelho', 'Fiction', 5, 5),
('Atomic Habits', 'James Clear', 'Self-Help', 4, 4),
('Wings of Fire', 'A.P.J. Abdul Kalam', 'Biography', 3, 3),
('Rich Dad Poor Dad', 'Robert Kiyosaki', 'Finance', 4, 4),
('Harry Potter', 'J.K. Rowling', 'Fantasy', 6, 6);


-- SAMPLE MEMBER DATA


INSERT INTO members1 (name, email, join_date, status)
VALUES
('Amit Sharma', 'amit@example.com', '2026-01-10', 'active'),
('Priya Patil', 'priya@example.com', '2026-02-15', 'active'),
('Rahul Verma', 'rahul@example.com', '2026-03-01', 'active'),
('Sneha Joshi', 'sneha@example.com', '2026-04-12', 'active'),
('Karan Mehta', 'karan@example.com', '2026-05-20', 'inactive');

-- Check inserted data

SELECT * FROM books1;
SELECT * FROM members1;
SELECT * FROM book_issues1;



-- CREATE: ADD A NEW BOOK


INSERT INTO books
(title, author, category, total_copies, available_copies)
VALUES
('Deep Work', 'Cal Newport', 'Productivity', 3, 3);

-- ADD A NEW MEMBER

INSERT INTO members (name, email, join_date, status)
VALUES
('Neha Kulkarni', 'neha@example.com', CURDATE(), 'active');


-- READ: VIEW BOOKS AND MEMBERS


SELECT * FROM books;

SELECT * FROM members;

SELECT *
FROM books
WHERE available_copies > 0;

SELECT *
FROM members
WHERE status = 'active';



-- UPDATE: ADD 2 COPIES OF A BOOK


UPDATE books
SET total_copies = total_copies + 2,
    available_copies = available_copies + 2
WHERE book_id = 1;

-- CHANGE MEMBER STATUS

UPDATE members
SET status = 'inactive'
WHERE member_id = 2;



-- DELETE: DELETE A BOOK OR MEMBER
-- Run only if no issue records reference the record.


DELETE FROM books
WHERE book_id = 6;

DELETE FROM members
WHERE member_id = 6;



DELIMITER $$


-- PROCEDURE: ISSUE A BOOK


CREATE PROCEDURE issue_book(
    IN p_book_id INT,
    IN p_member_id INT,
    IN p_due_date DATE
)
BEGIN
    DECLARE v_available INT DEFAULT NULL;
    DECLARE v_status VARCHAR(10) DEFAULT NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    -- Lock the book record to prevent conflicting issues.
    SELECT available_copies
    INTO v_available
    FROM books
    WHERE book_id = p_book_id
    FOR UPDATE;

    IF v_available IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Book does not exist';
    END IF;

    IF v_available <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'No copies available';
    END IF;

    SELECT status
    INTO v_status
    FROM members
    WHERE member_id = p_member_id;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Member does not exist';
    END IF;

    IF v_status <> 'active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Member is inactive';
    END IF;

    IF p_due_date < CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Due date cannot be in the past';
    END IF;

    INSERT INTO book_issues
        (book_id, member_id, issue_date, due_date, return_date)
    VALUES
        (p_book_id, p_member_id, CURDATE(), p_due_date, NULL);

    UPDATE books
    SET available_copies = available_copies - 1
    WHERE book_id = p_book_id;

    COMMIT;
END$$


-- PROCEDURE: RETURN A BOOK


CREATE PROCEDURE return_book(
    IN p_issue_id INT
)
BEGIN
    DECLARE v_book_id INT DEFAULT NULL;
    DECLARE v_return_date DATE DEFAULT NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT book_id, return_date
    INTO v_book_id, v_return_date
    FROM book_issues
    WHERE issue_id = p_issue_id
    FOR UPDATE;

    IF v_book_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Issue record does not exist';
    END IF;

    IF v_return_date IS NOT NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Book has already been returned';
    END IF;

    UPDATE book_issues
    SET return_date = CURDATE()
    WHERE issue_id = p_issue_id;

    UPDATE books
    SET available_copies = available_copies + 1
    WHERE book_id = v_book_id;

    COMMIT;
END$$

DELIMITER ;



-- Issue book 1 to member 1, due in 14 days
CALL issue_book(1, 1, DATE_ADD(CURDATE(), INTERVAL 14 DAY));

-- Issue book 2 to member 2, due in 7 days
CALL issue_book(2, 2, DATE_ADD(CURDATE(), INTERVAL 7 DAY));

-- View the issue records
SELECT * FROM book_issues;

-- Return issue record 1
CALL return_book(1);

-- Check available copies after return
SELECT book_id, title, total_copies, available_copies
FROM books;





-- 1. HOW MANY BOOKS ARE IN THE LIBRARY?

SELECT
    SUM(total_copies) AS total_physical_copies,
    SUM(available_copies) AS available_copies,
    SUM(total_copies - available_copies) AS copies_not_available
FROM books;



-- 2. LIST BOOKS CURRENTLY AVAILABLE


SELECT
    book_id,
    title,
    author,
    available_copies
FROM books
WHERE available_copies > 0
ORDER BY title;



-- 3. WHICH MEMBER BORROWED WHICH BOOK?


SELECT
    bi.issue_id,
    m.member_id,
    m.name AS member_name,
    b.title AS book_title,
    bi.issue_date,
    bi.due_date,
    bi.return_date
FROM book_issues AS bi
JOIN members AS m
    ON bi.member_id = m.member_id
JOIN books AS b
    ON bi.book_id = b.book_id
ORDER BY bi.issue_date DESC;



-- 4. BOOKS CURRENTLY BORROWED


SELECT
    m.name AS member_name,
    b.title AS book_title,
    bi.issue_date,
    bi.due_date
FROM book_issues AS bi
JOIN members AS m
    ON bi.member_id = m.member_id
JOIN books AS b
    ON bi.book_id = b.book_id
WHERE bi.return_date IS NULL
ORDER BY bi.due_date;


-- 5. FIND OVERDUE BOOKS


SELECT
    bi.issue_id,
    m.name AS member_name,
    m.email,
    b.title AS book_title,
    bi.due_date,
    DATEDIFF(CURDATE(), bi.due_date) AS days_overdue
FROM book_issues AS bi
JOIN members AS m
    ON bi.member_id = m.member_id
JOIN books AS b
    ON bi.book_id = b.book_id
WHERE bi.return_date IS NULL
  AND bi.due_date < CURDATE()
ORDER BY bi.due_date;



-- 6. TOP 5 MOST BORROWED BOOKS
-- Includes historical issues, even if returned.


SELECT
    b.book_id,
    b.title,
    b.author,
    COUNT(bi.issue_id) AS times_borrowed
FROM books AS b
LEFT JOIN book_issues AS bi
    ON b.book_id = bi.book_id
GROUP BY
    b.book_id,
    b.title,
    b.author
ORDER BY times_borrowed DESC, b.title
LIMIT 5;



-- 7. MOST ACTIVE MEMBERS


SELECT
    m.member_id,
    m.name,
    COUNT(bi.issue_id) AS total_books_borrowed
FROM members AS m
LEFT JOIN book_issues AS bi
    ON m.member_id = bi.member_id
GROUP BY m.member_id, m.name
ORDER BY total_books_borrowed DESC, m.name;


-- 8. MEMBERS WHO HAVE NEVER BORROWED A BOOK


SELECT
    m.member_id,
    m.name,
    m.email
FROM members AS m
LEFT JOIN book_issues AS bi
    ON m.member_id = bi.member_id
WHERE bi.issue_id IS NULL;



-- 9. COUNT CURRENTLY ACTIVE ISSUES


SELECT COUNT(*) AS currently_issued_books
FROM book_issues
WHERE return_date IS NULL;



-- 10. COUNT BOOKS BY CATEGORY


SELECT
    category,
    COUNT(*) AS different_book_titles,
    SUM(total_copies) AS total_copies,
    SUM(available_copies) AS available_copies
FROM books
GROUP BY category
ORDER BY total_copies DESC;



-- 11. COMPLETE ISSUE AND RETURN HISTORY


SELECT
    bi.issue_id,
    m.name AS member_name,
    b.title AS book_title,
    bi.issue_date,
    bi.due_date,
    bi.return_date,
    CASE
        WHEN bi.return_date IS NULL
             AND bi.due_date < CURDATE()
            THEN 'Overdue - Not Returned'
        WHEN bi.return_date IS NULL
            THEN 'Not Returned'
        WHEN bi.return_date > bi.due_date
            THEN 'Returned Late'
        ELSE 'Returned On Time'
    END AS issue_status
FROM book_issues AS bi
JOIN members AS m
    ON bi.member_id = m.member_id
JOIN books AS b
    ON bi.book_id = b.book_id
ORDER BY bi.issue_id DESC;



-- 12. BOOKS THAT HAVE NEVER BEEN BORROWED


SELECT
    b.book_id,
    b.title,
    b.author
FROM books AS b
LEFT JOIN book_issues AS bi
    ON b.book_id = bi.book_id
WHERE bi.issue_id IS NULL;




-- Books borrowed more than once
SELECT
    b.title,
    COUNT(bi.issue_id) AS borrow_count
FROM books AS b
JOIN book_issues AS bi
    ON b.book_id = bi.book_id
GROUP BY b.book_id, b.title
HAVING COUNT(bi.issue_id) > 1
ORDER BY borrow_count DESC;


-- Issues created this month
SELECT *
FROM book_issues
WHERE YEAR(issue_date) = YEAR(CURDATE())
  AND MONTH(issue_date) = MONTH(CURDATE());


-- Books returned late
SELECT
    m.name AS member_name,
    b.title AS book_title,
    bi.due_date,
    bi.return_date,
    DATEDIFF(bi.return_date, bi.due_date) AS days_late
FROM book_issues AS bi
JOIN members AS m
    ON bi.member_id = m.member_id
JOIN books AS b
    ON bi.book_id = b.book_id
WHERE bi.return_date > bi.due_date
ORDER BY days_late DESC;


-- Members who currently have 2 or more books
SELECT
    m.member_id,
    m.name,
    COUNT(*) AS current_borrowings
FROM members AS m
JOIN book_issues AS bi
    ON m.member_id = bi.member_id
WHERE bi.return_date IS NULL
GROUP BY m.member_id, m.name
HAVING COUNT(*) >= 2;


-- Search books by title
SELECT *
FROM books
WHERE title LIKE '%Harry%';




-- Check all tables
SHOW TABLES;

-- Check table structures
DESCRIBE books;
DESCRIBE members;
DESCRIBE book_issues;

-- Check current inventory
SELECT
    book_id,
    title,
    total_copies,
    available_copies,
    total_copies - available_copies AS copies_not_available
FROM books;

-- Check active and inactive members
SELECT status, COUNT(*) AS member_count
FROM members
GROUP BY status;

-- Check stored procedures
SHOW PROCEDURE STATUS
WHERE Db = 'library_management';

