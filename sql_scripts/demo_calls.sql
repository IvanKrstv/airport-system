-- Демо CALL-ове за защитата. Изпълнявай блок по блок в DataGrip
-- (маркираш целия блок от BEGIN до ROLLBACK и Ctrl+Enter).
-- Блоковете с BEGIN ... ROLLBACK НЕ оставят промени в базата.
-- sell_ticket прави собствен COMMIT -> пуска се БЕЗ BEGIN (autocommit), чисти се накрая (секция 7).


-- =====================================================================
-- 1) sp_insert_update_passenger  (Insert/Update с валидации)
-- =====================================================================

-- INSERT: passenger_id = NULL -> нов пътник
BEGIN;
CALL sp_insert_update_passenger(NULL, 'BG9999999', 'Ivan Demo', 'Bulgaria');
SELECT * FROM Passenger WHERE passport_id = 'BG9999999';
ROLLBACK;

-- 1b. UPDATE: passenger_id = 1 -> редакция (trim + държава без значение от главни/малки букви)
BEGIN;
CALL sp_insert_update_passenger(1, 'BG1000001', '  Georgi Ivanov Petrov  ', 'germany');
SELECT p.passenger_id, p.passport_id, p.passenger_name, c.country_name
FROM Passenger p JOIN Country c ON c.country_id = p.country_id
WHERE p.passenger_id = 1;
ROLLBACK;

-- 1c. Валидации (всеки ред трябва да даде грешка)
CALL sp_insert_update_passenger(NULL, 'BG1000002', 'Dup Person', 'Bulgaria'); -- Passport ID ... already exists
CALL sp_insert_update_passenger(NULL, '   ', 'No Passport', 'Bulgaria');      -- Passport ID cannot be null or empty
CALL sp_insert_update_passenger(NULL, 'BG9999998', '', 'Bulgaria');           -- Passenger name cannot be null or empty
CALL sp_insert_update_passenger(NULL, 'BG9999998', 'Ivan Demo', 'Narnia');    -- There is no such country in the record.
CALL sp_insert_update_passenger(999, 'BG9999998', 'Ivan Demo', 'Bulgaria');   -- Passenger with ID 999 not found


-- =====================================================================
-- 2) sp_delete_flight  (Delete)
-- =====================================================================

-- 2a. Полет с билети без force -> грешка
CALL sp_delete_flight(1);                 -- Cannot delete flight 1 - has tickets ...

-- 2b. С force -> трие билетите и полета (в транзакция, за да не се загуби нищо)
BEGIN;
SELECT COUNT(*) AS tickets_before FROM Ticket WHERE flight_id = 1;
CALL sp_delete_flight(1, TRUE);
SELECT COUNT(*) AS tickets_after FROM Ticket WHERE flight_id = 1;
SELECT COUNT(*) AS flight_left FROM Flight WHERE flight_id = 1;
ROLLBACK;

-- 2c. Полет без билети -> трие се директно без force
--     (временен полет; DO блок, защото CALL не приема подзаявка като аргумент)
BEGIN;
DO $$
DECLARE v_id INTEGER;
BEGIN
    INSERT INTO Flight (flight_timestamp, price, plane_id, from_destination_id, to_destination_id)
    VALUES ('2027-01-15 10:00', 99, 4, 1, 3)
    RETURNING flight_id INTO v_id;

    CALL sp_delete_flight(v_id);
    RAISE NOTICE 'Flight % created and deleted, still exists: %', v_id,
        EXISTS (SELECT 1 FROM Flight WHERE flight_id = v_id);
END $$;
ROLLBACK;

-- 2d. Несъществуващ полет
CALL sp_delete_flight(999);               -- Flight with ID 999 not found


-- =====================================================================
-- 3) sp_revenue_report  (ФУНКЦИЯ: JOIN + GROUP BY, връща таблица)
-- =====================================================================

SELECT * FROM sp_revenue_report();                            -- всички продажби
SELECT * FROM sp_revenue_report('2026-09-01', '2026-09-30');   -- само за септември
SELECT * FROM sp_revenue_report(p_date_from => '2026-10-01');  -- именуван параметър, само "от"


-- =====================================================================
-- 4) sp_revenue_report_cursor  (JOIN + GROUP BY, връща REFCURSOR)
--    Курсорът живее до края на транзакцията -> BEGIN, CALL, FETCH, COMMIT
-- =====================================================================

BEGIN;
CALL sp_revenue_report_cursor('2026-08-01', '2026-12-31', 'revenue_cursor');
FETCH ALL FROM revenue_cursor;
COMMIT;

-- Валидация на периода -> грешка
CALL sp_revenue_report_cursor('2026-12-01', '2026-01-01');   -- The start date cannot be after the end date.


-- =====================================================================
-- 5) sp_flight_stats  (OUT параметри: продадени, приход, свободни места)
--    На мястото на OUT параметрите се подава NULL
-- =====================================================================

CALL sp_flight_stats(1, NULL, NULL, NULL);
CALL sp_flight_stats(6, NULL, NULL, NULL);
CALL sp_flight_stats(999, NULL, NULL, NULL);   -- Flight with this ID does not exist.

-- проверка на ръка, че числата съвпадат:
SELECT COUNT(*) AS sold, SUM(final_price) AS revenue FROM Ticket WHERE flight_id = 1;


-- =====================================================================
-- 6) sell_ticket  (ТРАНЗАКЦИЯ върху Passenger + Ticket, COMMIT/ROLLBACK)
--    !!! Пуска се БЕЗ BEGIN (autocommit), иначе: invalid transaction termination
-- =====================================================================

-- 6a. Нов пътник + билет, полет 6, място 2A (Business, +50%): 165.00 * 1.5 = 247.50
CALL sell_ticket(6, '2A', 'BG9000001', 'Demo Passenger', 'Bulgaria', 1);

SELECT t.ticket_id, p.passport_id, p.passenger_name, s.seat_name, sc.seat_class_name, t.final_price
FROM Ticket t
JOIN Passenger p ON p.passenger_id = t.passenger_id
JOIN Seat s ON s.seat_id = t.seat_id
JOIN SeatClass sc ON sc.seat_class_id = s.seat_class_id
WHERE p.passport_id = 'BG9000001';

-- 6b. Съществуващ пътник (име/държава не са нужни), полет 2, място 1A (First, +100%): 120 * 2 = 240.00
CALL sell_ticket(2, '1A', 'BG1000003', NULL, NULL, 2);

-- 6c. ROLLBACK демо: НОВ пътник + ВЕЧЕ ЗАЕТО място -> грешка
CALL sell_ticket(6, '2A', 'BG9000002', 'Should Not Exist', 'Bulgaria', 1);  -- Seat 2A is already taken on flight 6
-- пътникът НЕ е създаден, въпреки че INSERT-ът в Passenger е минал преди грешката:
SELECT COUNT(*) AS should_be_0 FROM Passenger WHERE passport_id = 'BG9000002';

-- 6d. Други валидации (всички дават грешка)
CALL sell_ticket(6, '9Z', 'BG9000003', 'X', 'Bulgaria', 1);    -- Seat 9Z does not exist on the plane of flight 6
CALL sell_ticket(999, '1A', 'BG9000003', 'X', 'Bulgaria', 1);  -- Flight 999 not found
CALL sell_ticket(6, '1A', 'BG9000003', 'X', 'Bulgaria', 99);   -- Employee 99 not found
CALL sell_ticket(6, '1A', 'BG9000003', NULL, 'Bulgaria', 1);   -- A name is required for a new passenger
CALL sell_ticket(6, '1A', 'BG9000003', 'X', 'Narnia', 1);      -- There is no such country in the record.

-- 6e. Защо без BEGIN: това дава грешка "invalid transaction termination"
BEGIN;
CALL sell_ticket(6, '1A', 'BG9000004', 'X', 'Bulgaria', 1);
ROLLBACK;


-- =====================================================================
-- 7) ПОЧИСТВАНЕ след секция 6
-- =====================================================================

DELETE FROM Ticket
WHERE (flight_id = 6 AND seat_id = (SELECT s.seat_id FROM Seat s JOIN Flight f ON f.plane_id = s.plane_id
                                    WHERE f.flight_id = 6 AND s.seat_name = '2A'))
   OR (flight_id = 2 AND seat_id = (SELECT s.seat_id FROM Seat s JOIN Flight f ON f.plane_id = s.plane_id
                                    WHERE f.flight_id = 2 AND s.seat_name = '1A'));
DELETE FROM Passenger WHERE passport_id LIKE 'BG9000%';


-- =====================================================================
-- БОНУС: тригери и ограничения (всеки ред дава грешка)
-- =====================================================================

-- Тригер: място от друг самолет (seat 7 не е в самолета на полет 1)
INSERT INTO Ticket (seat_id, flight_id, passenger_id, employee_id, final_price) VALUES (7, 1, 1, 1, 100);
-- Тригер: смяна на самолета на полет с билети
UPDATE Flight SET plane_id = 4 WHERE flight_id = 1;
-- Тригер: преместване на продадено място в друг самолет
UPDATE Seat SET plane_id = 4 WHERE seat_id = (SELECT seat_id FROM Ticket WHERE flight_id = 1 LIMIT 1);
-- UNIQUE(seat_id, flight_id): двоен билет за едно място
INSERT INTO Ticket (seat_id, flight_id, passenger_id, employee_id, final_price)
SELECT seat_id, flight_id, 2, 1, 100 FROM Ticket WHERE flight_id = 1 LIMIT 1;
-- CHECK: полет от и до същата дестинация
INSERT INTO Flight (flight_timestamp, price, plane_id, from_destination_id, to_destination_id)
VALUES ('2027-01-01 10:00', 100, 4, 1, 1);
-- CHECK: отрицателна цена
INSERT INTO Flight (flight_timestamp, price, plane_id, from_destination_id, to_destination_id)
VALUES ('2027-01-01 10:00', -5, 4, 1, 2);
-- FK: изтриване на държава, която се ползва
DELETE FROM Country WHERE country_name = 'Bulgaria';
