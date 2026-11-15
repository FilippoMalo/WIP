import pandas as pd
import numpy as np
import random
from datetime import datetime, timedelta
from faker import Faker

# Inizializzo Faker per generare nomi finti
fake = Faker('it_IT')
Faker.seed(42)
random.seed(42)

# --- PARAMETRI DI BASE ---
NUM_SERIALS = 3000 # Quanti pezzi unici fisici simuliamo

draw_codes = [
    {'code': 'PN-AERO-01', 'base_cost': 1200.00},
    {'code': 'PN-SUSP-99', 'base_cost': 3500.00},
    {'code': 'PN-ELEC-44', 'base_cost': 450.00},
    {'code': 'PN-CHAS-12', 'base_cost': 8500.00}
]

operators = [fake.name() for _ in range(5)]
valid_orders = ['WO-CHASSIS-01', 'WO-CHASSIS-02', 'WO-R&D-AERO', 'WO-TEST-MULE', 'WO-ELECTRICS']

# Lista che conterrà tutte le transazioni (righe del dataset)
transactions = []
transaction_id = 1

# Data di inizio simulazione (es. 1 Gennaio 2026)
start_date = datetime(2026, 1, 1, 8, 0, 0)

# --- GENERAZIONE DEL CICLO DI VITA DEI COMPONENTI ---
for i in range(NUM_SERIALS):
    # 1. Scelta del pezzo
    part = random.choice(draw_codes)
    draw_code = part['code']
    serial_number = f"SN-{i:04d}" # Genera SN-0000, SN-0001, ecc.
    
    # Simulo una fluttuazione di costo del +/- 10% dovuta a lotti di acquisto diversi (vitale per il FIFO)
    actual_cost = round(part['base_cost'] * random.uniform(0.90, 1.10), 2)
    
    # 2. EVENTO INBOUND (Ingresso a magazzino)
    # Avviene in un giorno a caso nei primi 3 mesi
    inbound_date = start_date + timedelta(days=random.randint(0, 90), hours=random.randint(0, 8), minutes=random.randint(0, 59))
    
    transactions.append({
        'id': transaction_id,
        'draw_code': draw_code,
        'serial_number': serial_number,
        'data_operation': inbound_date.strftime('%Y-%m-%d %H:%M:%S'),
        'transaction_type': 'INBOUND',
        'description_operation': 'Goods receipt and serialization',
        'assigned_order': 'NEUTRAL_STOCK',
        'operator': 'Warehouse_Receiver',
        'unit_cost': actual_cost,
        'qty': 1
    })
    transaction_id += 1
    
    # 3. EVENTO PICKING (Prelievo con Late Binding)
    # Avviene da 1 a 30 giorni DOPO l'ingresso a magazzino
    picking_date = inbound_date + timedelta(days=random.randint(1, 30), hours=random.randint(1, 8))
    assigned_order = random.choice(valid_orders)
    operator = random.choice(operators)
    
    transactions.append({
        'id': transaction_id,
        'draw_code': draw_code,
        'serial_number': serial_number,
        'data_operation': picking_date.strftime('%Y-%m-%d %H:%M:%S'),
        'transaction_type': 'PICKING',
        'description_operation': 'Late binding consumption',
        'assigned_order': assigned_order,
        'operator': operator,
        'unit_cost': actual_cost,
        'qty': -1 # -1 perché esce dal magazzino
    })
    transaction_id += 1

# --- CREAZIONE DATAFRAME E SALVATAGGIO ---
df = pd.DataFrame(transactions)

# Ordiniamo cronologicamente il dataset per renderlo realistico
df['data_operation'] = pd.to_datetime(df['data_operation'])
df = df.sort_values(by='data_operation').reset_index(drop=True)

# Ricreo gli ID progressivi dopo l'ordinamento cronologico
df['id'] = range(1, len(df) + 1)

print(df.head(10)) # Mostra le prime 10 righe a schermo
print(f"\nDataset generato con successo: {len(df)} transazioni totali.")

# Salva il dataset nella cartella corretta
df.to_csv('data/raw_synthetic/inventory_transactions.csv', index=False)