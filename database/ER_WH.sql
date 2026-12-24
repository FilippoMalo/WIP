-- ============================================================================
-- Part Management ER – First Draft (MySQL / MariaDB for XAMPP / phpMyAdmin)
-- Assumptions:
--   * Universal serial_id exists end-to-end across the system
--   * Late Binding: po_detailed references the General Job; real job_code is bound
--     at pick/execution in assembly_fitment, test_run, and event_run
--   * Excluded: pre-pick job reallocation & Redundant/Old-items warehouse
-- ============================================================================

create database if not exists part_management;
use part_management;

-- 1. Master & Planning Entities
CREATE TABLE supplier (
    supplier_id      VARCHAR(64)  NOT NULL,
    supplier_name    VARCHAR(128) NOT NULL,
    contact_email    VARCHAR(128) NULL,
    PRIMARY KEY (supplier_id)
);

CREATE TABLE item_catalogue (
    part_id          VARCHAR(64)  NOT NULL,
    description      VARCHAR(255) NULL,
    PRIMARY KEY (part_id)
);

CREATE TABLE bom_line (
    bom_line_id      VARCHAR(64)   NOT NULL,
    parent_part_id   VARCHAR(64)   NOT NULL,
    child_part_id    VARCHAR(64)   NOT NULL,
    qty_per_unit     INT NOT NULL DEFAULT 1,
    PRIMARY KEY (bom_line_id),
    UNIQUE (parent_part_id, child_part_id),
    CONSTRAINT fk_bom_parent FOREIGN KEY (parent_part_id) REFERENCES item_catalogue(part_id),
    CONSTRAINT fk_bom_child  FOREIGN KEY (child_part_id)  REFERENCES item_catalogue(part_id)
);

CREATE TABLE job (
    job_code         VARCHAR(64)  NOT NULL,
    job_type         VARCHAR(32)  NOT NULL, -- e.g. GENERAL, TEST, EVENT, R&D
    description      VARCHAR(255) NULL,
    PRIMARY KEY (job_code)
);

CREATE TABLE warehouse (
    warehouse_id     VARCHAR(64)  NOT NULL,
    name             VARCHAR(64)  NOT NULL, -- Transit, Quality, Fiscal
    zone_type        VARCHAR(32)  NOT NULL, -- STORAGE, ASSEMBLY, TEST, EVENT
    PRIMARY KEY (warehouse_id)
);

-- 2. Procurement Chain (1 PR -> N POs; 1 PO -> 1 PR)
CREATE TABLE purchase_request (
    pr_id                 VARCHAR(64)  NOT NULL,
    pr_number             VARCHAR(64)  NOT NULL,
    is_priority           BOOLEAN      NOT NULL DEFAULT FALSE, -- Flagged for priority drawer
    needed_by_date        DATE         NOT NULL,               -- Used by Quality Senior
    created_at            DATETIME     NOT NULL,
    status                VARCHAR(32)  NOT NULL,
    PRIMARY KEY (pr_id),
    UNIQUE (pr_number)
);

CREATE TABLE pr_detailed (
    pr_detailed_id  VARCHAR(64) NOT NULL,
    pr_id           VARCHAR(64) NOT NULL,
    part_id         VARCHAR(64) NOT NULL,
    requested_qty   INT         NOT NULL,
    PRIMARY KEY (pr_detailed_id),
    FOREIGN KEY (pr_id)   REFERENCES purchase_request(pr_id),
    FOREIGN KEY (part_id) REFERENCES item_catalogue(part_id)
);

CREATE TABLE purchase_order (
    po_number        VARCHAR(64)  NOT NULL,
    pr_id            VARCHAR(64)  NOT NULL,
    supplier_id      VARCHAR(64)  NOT NULL,
    order_date       DATE         NOT NULL,
    status           VARCHAR(32)  NOT NULL,
    PRIMARY KEY (po_number),
    CONSTRAINT fk_po_pr       FOREIGN KEY (pr_id)       REFERENCES purchase_request(pr_id),
    CONSTRAINT fk_po_supplier FOREIGN KEY (supplier_id) REFERENCES supplier(supplier_id)
);

CREATE TABLE po_detailed (
    po_detailed_id       VARCHAR(64)   NOT NULL,
    po_number            VARCHAR(64)   NOT NULL,
    part_id          VARCHAR(64)   NOT NULL,
    general_job_code   VARCHAR(64)   NOT NULL, -- Late binding default (General Job)
    ordered_qty      INT NOT NULL,
    unit_cost        DECIMAL(12,4) NOT NULL,
    currency         CHAR(3)       NOT NULL DEFAULT 'EUR',
    PRIMARY KEY (po_detailed_id),
    CONSTRAINT fk_podetailed_po   FOREIGN KEY (po_number)          REFERENCES purchase_order(po_number),
    CONSTRAINT fk_podetailed_part FOREIGN KEY (part_id)        REFERENCES item_catalogue(part_id),
    CONSTRAINT fk_podetailed_job  FOREIGN KEY (general_job_code) REFERENCES job(job_code)
);

-- 3. Goods Receiving & Partial Deliveries
CREATE TABLE delivery (
    delivery_id      VARCHAR(64)  NOT NULL,
    po_number            VARCHAR(64)  NOT NULL,
    delivery_note    VARCHAR(64)  NOT NULL,
    received_at      DATETIME     NOT NULL,
    PRIMARY KEY (delivery_id),
    CONSTRAINT fk_delivery_po FOREIGN KEY (po_number) REFERENCES purchase_order(po_number)
);

CREATE TABLE delivery_detailed (
    delivery_detailed_id VARCHAR(64)   NOT NULL,
    delivery_id      VARCHAR(64)   NOT NULL,
    po_detailed_id       VARCHAR(64)   NOT NULL,
    received_qty     INT NOT NULL,
    PRIMARY KEY (delivery_detailed_id),
    CONSTRAINT fk_delline_delivery FOREIGN KEY (delivery_id) REFERENCES delivery(delivery_id),
    CONSTRAINT fk_delline_poline   FOREIGN KEY (po_detailed_id)  REFERENCES po_detailed(po_detailed_id)
);

-- 4. Serialized Physical Item & QC Lifecycle
CREATE TABLE item (
    serial_id            VARCHAR(64)  NOT NULL,
    delivery_detailed_id     VARCHAR(64)  NOT NULL, -- with it we can reach po_detailed_id and po_number
    part_id              VARCHAR(64)  NOT NULL,
    current_warehouse_id VARCHAR(64)  NULL, -- A fitted or destroyed part is in no warehouse
    lifecycle_status     VARCHAR(32)  NOT NULL, -- TRANSIT, QC, FISCAL, IN_TEST, IN_EVENT, DECOMMISSIONED, SCRAP
    intended_use         VARCHAR(32)  NULL,     -- Label: EVENT, DURABILITY_TEST, NORMAL_TEST, DEVELOPMENT
    qc_start_at          DATETIME     NULL,
    qc_finish_at         DATETIME     NULL,
    qc_outcome           VARCHAR(32)  NULL,     -- PASS, FAIL_SCRAP
    PRIMARY KEY (serial_id),
    CONSTRAINT fk_item_delline  FOREIGN KEY (delivery_detailed_id)     REFERENCES delivery_detailed(delivery_detailed_id),
    CONSTRAINT fk_item_part     FOREIGN KEY (part_id)              REFERENCES item_catalogue(part_id),
    CONSTRAINT fk_item_wh       FOREIGN KEY (current_warehouse_id) REFERENCES warehouse(warehouse_id)
);

CREATE TABLE supplier_claim (
    claim_id         VARCHAR(64)  NOT NULL,
    serial_id        VARCHAR(64)  NOT NULL,
    supplier_id      VARCHAR(64)  NOT NULL,
    opened_at        DATETIME     NOT NULL,
    status           VARCHAR(32)  NOT NULL, -- OPEN, RESOLVED, CLOSED
    reason           TEXT         NULL,
    PRIMARY KEY (claim_id),
    CONSTRAINT fk_claim_item     FOREIGN KEY (serial_id)   REFERENCES item(serial_id),
    CONSTRAINT fk_claim_supplier FOREIGN KEY (supplier_id) REFERENCES supplier(supplier_id)
);

-- 5. Reuse & Stock Movement History (Fiscal Warehouse Return Loops)
CREATE TABLE stock_movement (
    movement_id       VARCHAR(64)  NOT NULL,
    serial_id         VARCHAR(64)  NOT NULL,
    from_warehouse_id VARCHAR(64)  NULL,
    to_warehouse_id   VARCHAR(64)  NULL, -- A decommissioned part is in no warehouse
    job_code            VARCHAR(64)  NULL,
    movement_type     VARCHAR(32)  NOT NULL, -- RECEIPT, QC_IN, FISCAL_IN, PICK_TEST, PICK_EVENT, RETURN_FISCAL, DECOMMISSION
    moved_at          DATETIME     NOT NULL,
    PRIMARY KEY (movement_id),
    CONSTRAINT fk_mov_item    FOREIGN KEY (serial_id)         REFERENCES item(serial_id),
    CONSTRAINT fk_mov_from_wh FOREIGN KEY (from_warehouse_id) REFERENCES warehouse(warehouse_id),
    CONSTRAINT fk_mov_to_wh   FOREIGN KEY (to_warehouse_id)   REFERENCES warehouse(warehouse_id),
    CONSTRAINT fk_mov_job     FOREIGN KEY (job_code)            REFERENCES job(job_code)
);

-- 6. Assembly & Fitment (Parent/Child & BoM Overrun Tracking)
CREATE TABLE assembly_fitment (
    fitment_id       VARCHAR(64)  NOT NULL,
    parent_serial_id VARCHAR(64)  NULL,
    child_serial_id  VARCHAR(64)  NOT NULL,
    bom_line_id      VARCHAR(64)  NULL,
    job_code           VARCHAR(64)  NOT NULL, -- Real job bound at assembly/pick
    is_replacement   BOOLEAN      NOT NULL DEFAULT FALSE,
    overrun_flag     BOOLEAN      NOT NULL DEFAULT FALSE, -- True if replacement exceeds BoM qty
    fitted_at        DATETIME     NOT NULL,
    PRIMARY KEY (fitment_id),
    CONSTRAINT fk_fit_bom    FOREIGN KEY (bom_line_id)      REFERENCES bom_line(bom_line_id),
    CONSTRAINT fk_fit_parent FOREIGN KEY (parent_serial_id) REFERENCES item(serial_id),
    CONSTRAINT fk_fit_child  FOREIGN KEY (child_serial_id)  REFERENCES item(serial_id),
    CONSTRAINT fk_fit_job    FOREIGN KEY (job_code)           REFERENCES job(job_code)
);

-- 7. Execution Entities (Late Binding happens here)
CREATE TABLE test_run (
    test_id            VARCHAR(64)  NOT NULL,
    serial_id          VARCHAR(64)  NOT NULL,
    job_code             VARCHAR(64)  NOT NULL, -- Real job bound at pick
    test_type          VARCHAR(32)  NOT NULL, -- DURABILITY, NORMAL, DEVELOPMENT
    started_at         DATETIME     NOT NULL,
    ended_at           DATETIME     NULL,
    part_destroyed     BOOLEAN      NOT NULL DEFAULT FALSE,
    escalated_to_event BOOLEAN      NOT NULL DEFAULT FALSE, -- One-way handoff to Detail C
    notes              TEXT         NULL,
    PRIMARY KEY (test_id),
    CONSTRAINT fk_test_item FOREIGN KEY (serial_id) REFERENCES item(serial_id),
    CONSTRAINT fk_test_job  FOREIGN KEY (job_code)    REFERENCES job(job_code)
);

CREATE TABLE event_run (
    event_id               VARCHAR(64)  NOT NULL,
    serial_id              VARCHAR(64)  NOT NULL,
    job_code               VARCHAR(64)  NOT NULL, -- Real job bound at pick
    event_name             VARCHAR(128) NOT NULL,
    started_at             DATETIME     NOT NULL,
    ended_at               DATETIME     NULL,
    post_event_test_passed BOOLEAN      NULL,     -- Detail C post-event check
    repaired_flag          BOOLEAN      NOT NULL DEFAULT FALSE,
    part_destroyed         BOOLEAN      NOT NULL DEFAULT FALSE,
    replaces_event_id      VARCHAR(64)  NULL,     -- Links replacement back to failed run
    notes                  TEXT         NULL,
    PRIMARY KEY (event_id),
    CONSTRAINT fk_event_item     FOREIGN KEY (serial_id)         REFERENCES item(serial_id),
    CONSTRAINT fk_event_job      FOREIGN KEY (job_code)            REFERENCES job(job_code),
    CONSTRAINT fk_event_replaces FOREIGN KEY (replaces_event_id) REFERENCES event_run(event_id)
);

SET FOREIGN_KEY_CHECKS = 1;