# Master's Thesis: WIP

**Author:** Filippo Malocco  
**Degree:** Master in Digital Transformation Management (University of Bologna)  
**Context:** Scuderia Ferrari 

---

## Executive Summary
This Design Science Research project aims to re-engineer the intralogistics and tracing process of "Direct Materials" to ensure strict compliance with FIA Financial Regulations. 
Moving away from pre-allocated stock and FIFO/Weighted Average costing, the project proposes a **Serialized Neutral Warehouse** with a **Late Binding** picking strategy.

## Research Questions & Objectives
1. **Traceability:** How can item-level serialization (RFID/Enhanced Barcode) combined with "Late Binding" improve the accuracy of Cost Cap reporting?
2. **Anomaly Detection:** How can Machine Learning identify undocumented scrap, anomalies, and bill-of-materials deviations in real-time?
3. **Audit Automation:** How can an LLM-powered Hybrid RAG system reduce the time required to generate compliance evidence for FIA auditors?

## Technical Architecture (The DSR Artifact)
The solution is built on a 3-tier architecture:
- **Level 1 (Data Layer):** Relational schema (MySQL) managing the Part Catalog, Theoretical BoM, Serialized Inventory, and Picking Transactions.
- **Level 2 (Validation & ML Layer):** Python-based Anomaly Detection pipeline (`scikit-learn` Isolation Forest) to score transaction risks.
- **Level 3 (AI/RAG Layer):** Tool-Calling LLM agent combining deterministic SQL queries (for accurate lineage) and Vector Search (`ChromaDB`) over FIA regulation PDFs.

## Repository Structure
- `/data/`: Synthetic datasets simulating 6 months of warehouse operations and anomalies.
- `/database/`: EER diagrams and MySQL DDL scripts.
- `/src/`: Python source code (Data Generator, Isolation Forest, Hybrid RAG).
- `/docs/`: BPMN 2.0 Process Models (As-Is vs To-Be).
- `/thesis/`: LaTeX source files for the final manuscript.