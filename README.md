<div align="center">

# ✈️ Airport System

**A PostgreSQL-powered airport management system with an interactive Streamlit dashboard.**

Manage flights, planes, passengers and staff, sell tickets through transactional stored procedures,
and explore revenue and occupancy reports — all from the browser.

![Python](https://img.shields.io/badge/Python-3.11+-3776AB?style=for-the-badge&logo=python&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-14+-4169E1?style=for-the-badge&logo=postgresql&logoColor=white)
![Streamlit](https://img.shields.io/badge/Streamlit-1.66-FF4B4B?style=for-the-badge&logo=streamlit&logoColor=white)
![uv](https://img.shields.io/badge/uv-package%20manager-DE5FE9?style=for-the-badge&logo=uv&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)

[Demo](#-demo) •
[Features](#-features) •
[Database](#%EF%B8%8F-database-design) •
[Getting started](#-getting-started) •
[Project structure](#-project-structure) •
[Under the hood](#-under-the-hood)

</div>

---

## 📖 About

Airport System is a database course project built around a fully normalized (3NF) relational model of an
airport: countries and destinations, aircraft manufacturers, models and planes, seats and seat classes,
flights, employees, passengers and the tickets that tie them all together.

The heavy lifting lives **in the database itself** — stored procedures, a function, a cursor-based report,
a multi-table transaction with `COMMIT`/`ROLLBACK`, and triggers that guard data integrity. A thin Python
layer and a Streamlit UI on top make all of it usable without writing a line of SQL.

## 🎬 Demo

A walkthrough of the app: managing data, selling tickets with validation, and the reports.

https://github.com/user-attachments/assets/8d286151-db95-4064-9509-348c963b1acb

## ✨ Features

| | |
|---|---|
| 🗂️ **Full CRUD for every table** | One generic data manager drives all 12 tables: add, edit, delete and view records in pop-up dialogs, with dropdowns for foreign keys instead of raw IDs. |
| 🎫 **Transactional ticket sales** | Tickets are sold through the `sell_ticket` procedure: it validates the seat, creates the passenger if needed, prices the ticket by seat class, and commits or rolls back as a single unit. |
| 📊 **8 interactive reports** | Multi-criteria flight search, budget flights, occupancy, revenue by seat class, top destinations, frequent travellers, idle planes and per-flight passenger lists, each with its own filters. |
| 📈 **Charts next to the data** | Every aggregate report pairs a sortable table with a bar chart. |
| 🛡️ **Integrity in the database** | `CHECK` / `UNIQUE` constraints plus triggers make it impossible to sell a seat that isn't on the flight's plane, or to move a plane that already has sold tickets. |
| 🧾 **Stored procedures, function & cursor** | Insert/update with validation, cascading flight delete, revenue report as both a table function and a `REFCURSOR` procedure, and flight statistics via `OUT` parameters. |

## 🗄️ Database design

12 tables, normalized to **3NF**. `Ticket` is the central junction table connecting a flight, a seat,
a passenger and the employee who sold it.

<div align="center">
  <img src="images/db_schema.png" alt="Database schema" width="850">
</div>

<details>
<summary><b>Relationship overview (Mermaid)</b></summary>

```mermaid
erDiagram
    Country ||--o{ Destination : has
    Country ||--o{ Passenger : "citizen of"
    Country ||--o{ Company : "based in"
    Company ||--o{ Model : manufactures
    Model ||--o{ Plane : "instance of"
    Plane ||--o{ Seat : contains
    SeatClass ||--o{ Seat : classifies
    Plane ||--o{ Flight : operates
    Destination ||--o{ Flight : "from / to"
    JobPosition ||--o{ Employee : holds
    Flight ||--o{ Ticket : "sold for"
    Seat ||--o{ Ticket : reserves
    Passenger ||--o{ Ticket : buys
    Employee ||--o{ Ticket : sells
```

</details>

### Stored procedures & functions

| Object | Type | What it does |
|---|---|---|
| `sp_insert_update_passenger` | Procedure | Inserts or updates a passenger with validation (empty fields, duplicate passport, unknown country). |
| `sp_delete_flight` | Procedure | Deletes a flight; refuses if it has sold tickets, unless `p_force` is set (then its tickets go too). |
| `sp_revenue_report` | Function | Revenue by route and seat class for a period (`JOIN` + `GROUP BY`), returned as a table. |
| `sp_revenue_report_cursor` | Procedure | The same report returned through a `REFCURSOR`. |
| `sell_ticket` | Procedure | **Transaction over several tables**: finds the seat, creates the passenger if new, calculates the final price, inserts the ticket, then `COMMIT` or `ROLLBACK`. |
| `sp_flight_stats` | Procedure | Tickets sold, revenue and free seats for a flight via `OUT` parameters. |

### Triggers

| Trigger | Guards against |
|---|---|
| `ticket_seat_matches_flight` | Selling a seat that belongs to a different plane than the flight's. |
| `flight_plane_locked` | Changing the plane of a flight that already has sold tickets. |
| `seat_plane_locked` | Moving an already sold seat to another plane. |

### Reports

| Report | SQL technique |
|---|---|
| 🔎 Search flights | Multiple optional criteria + date range |
| 💸 Budget flights | Nested query (price below the average) |
| 🪑 Occupancy per flight | `GROUP BY` with capacity vs. sold tickets |
| 👥 Passengers per flight | Multi-table `JOIN` |
| 💰 Revenue by seat class | Aggregation over a period |
| 🌍 Top destinations | `GROUP BY` + `ORDER BY` + `LIMIT` |
| 🧳 Frequent travellers | `GROUP BY` + `HAVING` |
| 🛬 Planes without flights | `NOT EXISTS` subquery |

All reports use `JOIN`s, take user-entered criteria, never use `SELECT *`, and are sortable by any column.

## 🚀 Getting started

### Prerequisites

- [Python 3.11+](https://www.python.org/)
- [PostgreSQL 14+](https://www.postgresql.org/download/) (procedures use `OUT` parameters)
- [uv](https://docs.astral.sh/uv/getting-started/installation/)

### 1. Clone the repository

```bash
git clone https://github.com/IvanKrstv/airport-system.git
cd airport-system
```

### 2. Create the database

Create an empty database, then run the SQL scripts **in this order**:

```bash
createdb airport

psql -d airport -f sql_scripts/schema.sql      # tables (⚠️ drops existing ones!)
psql -d airport -f sql_scripts/procedures.sql  # stored procedures + function
psql -d airport -f sql_scripts/triggers.sql    # integrity triggers
psql -d airport -f sql_scripts/seed.sql        # sample data
```

> `procedures.sql` and `triggers.sql` are safe to re-run at any time.

Optionally, explore the procedures and triggers directly in SQL with
[`sql_scripts/demo_calls.sql`](sql_scripts/demo_calls.sql). Run it **block by block** in a SQL client, not as a
whole script: many calls fail on purpose to show the validation. The `sell_ticket` section commits real
data, which the cleanup section after it removes.

### 3. Configure the connection

Copy the example file and fill in your own values:

```bash
cp .env.example .env
```

```env
DB_NAME=airport
DB_USER=postgres
DB_PASSWORD=your_password
DB_HOST=localhost
DB_PORT=5432
```

### 4. Run the app

```bash
uv run airport-system
```

`uv` installs the dependencies automatically on first run. The app opens at
**http://localhost:8501**. Any extra arguments are passed on to Streamlit:

```bash
uv run airport-system --server.port 8502
```

## 🧭 Using the app

The sidebar is split into two sections:

- **Manage data** — pick a table, then use **Add** (or **Sell ticket** for tickets) and the ✏️ / 🗑️ buttons
  on each row. Flights also have an ℹ️ button that opens their statistics and passenger list.
- **Reports**
  - **Flights** — Search · Budget flights · Occupancy · Flight details
  - **Revenue** — By route & class (switch between the function and the cursor version) · By seat class · Top destinations
  - **Fleet & passengers** — Planes without flights · Frequent travellers

## 📁 Project structure

```text
airport-system/
├── sql_scripts/
│   ├── schema.sql          # 12 tables, constraints
│   ├── procedures.sql      # 5 procedures + 1 function
│   ├── triggers.sql        # ticket / seat / plane integrity
│   ├── seed.sql            # sample data
│   └── demo_calls.sql      # ready-to-run CALLs demonstrating every procedure & trigger
├── src/airport_system/
│   ├── __init__.py         # `airport-system` entry point (launches Streamlit)
│   ├── main.py             # navigation & page setup
│   ├── crud_page.py        # generic CRUD page with dialogs
│   ├── db/
│   │   ├── connection.py   # connection, query & procedure helpers
│   │   ├── tables.py       # table/column metadata — single source of truth for CRUD
│   │   ├── crud.py         # parameterized SQL generated from tables.py
│   │   ├── procedures.py   # Python wrappers for stored procedures
│   │   ├── queries.py      # the 8 report queries
│   │   └── reports.py      # report wrappers with input validation
│   └── views/
│       ├── common.py       # shared UI helpers (tables, charts, filters)
│       ├── flights.py
│       ├── revenue.py
│       └── fleet.py
├── images/
│   └── db_schema.png       # database diagram
├── .env.example            # template for the DB connection settings
└── pyproject.toml
```

## 🔧 Under the hood

- **Metadata-driven CRUD.** Every table is described once in `db/tables.py` (columns, labels, types, foreign
  keys, editability). The CRUD page and all SQL in `db/crud.py` are generated from that description, so adding
  a table means adding one entry, not a new page.
- **Safe SQL.** All user input is passed as query parameters, never formatted into SQL strings.
- **Business rules where they belong.** Validation and pricing live in PL/pgSQL, so the rules hold no matter
  which client talks to the database. The UI mirrors them (e.g. it locks the *Plane* field once tickets exist)
  for a friendlier experience.
- **Historical pricing.** `Ticket.final_price` stores the price at the moment of sale, so later changes to a
  flight's price or a seat class surcharge don't rewrite past revenue.

> 💡 `sell_ticket` manages its own transaction, so it must be `CALL`ed with **autocommit on**
> (inside an explicit transaction PostgreSQL raises *invalid transaction termination*).

## 🛠️ Tech stack

| Layer | Technology |
|---|---|
| Database | PostgreSQL, PL/pgSQL |
| Backend | Python 3.11, psycopg 3, python-dotenv |
| Frontend | Streamlit |
| Tooling | uv |

## 📄 License

Distributed under the MIT License. See [`LICENSE`](LICENSE) for details.

<div align="center">

Made with ☕ and SQL by **[Ivan Krastev](https://github.com/IvanKrstv)**

⭐ If you find this project interesting, consider giving it a star!

</div>
