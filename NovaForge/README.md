# **🌌 NovaForge – Interstellar STX Mining Operations**

NovaForge is a galactic STX mining protocol built on the Stacks blockchain, where users (miners) can participate in interstellar expeditions, contribute cargo (STX), and earn rewards in the form of **crystals** and **resources**. Each mining expedition takes place in designated sectors managed by a fleet commander and governed by real-time operational statuses.

---

## 🚀 Overview

NovaForge simulates a decentralized, strategic STX mining operation. Users deploy STX to mining sectors, accumulate crystal shares, and extract resources over time. It introduces:

* Dynamic **sector creation and deployment**
* **Yield farming mechanics** based on cargo and orbit cycles
* **Federation taxation** and treasury accumulation
* Auto-deployment to optimal sectors
* Lock durations and return cycles

---

## ⚙️ Contract Architecture

### Constants

* `MIN-CARGO-LOAD`: Minimum required cargo for deployment (1 STX = `u1000000`)
* `FEDERATION-TAX`: 2.5% tax on returns (in basis points)
* `MAX-SECTORS`: Max active sectors = 10
* `HYPERSPACE-JUMPS`: 2100 blocks per jump cycle (\~2 weeks)

---

## 🧱 Key Data Structures

### Maps

| Name                 | Description                                                        |
| -------------------- | ------------------------------------------------------------------ |
| `mining-sectors`     | Contains sector details including capacity, status, and yield rate |
| `miner-expeditions`  | Tracks each miner’s activity and cargo in a sector                 |
| `sector-performance` | Metrics about yield and resources per orbit                        |
| `miner-fleet`        | Summary of total cargo and crystals for a miner                    |

### Data Vars

* `total-stx-mined`: Total STX contributed across all sectors
* `federation-treasury`: STX collected via tax
* `active-sectors`: Number of operational sectors
* `red-alert`: Emergency status preventing deployments

---

## 🛰️ Core Features

### ✅ Establish Sector

```clarity
(establish-sector sector-id station max-capacity lock-duration estimated-yield)
```

Only the **FLEET-COMMANDER** can create a new mining sector.

---

### ✅ Deploy to Sector

```clarity
(deploy-to-sector sector-id cargo)
```

Contribute STX to a specific sector and receive **crystal shares** based on the total contributed cargo.

---

### ✅ Auto-Deploy

```clarity
(auto-deploy cargo)
```

Automatically finds the best operational sector with capacity and deploys your cargo.

---

### ✅ Return from Sector

```clarity
(return-from-sector sector-id crystals-to-convert)
```

After the lock duration, miners can convert crystals back into STX (minus a 2.5% tax). Only possible after `return-at` block.

---

### ✅ Extract Resources

```clarity
(extract-resources sector-id)
```

Based on cargo and sector yield rate, this simulates periodic resource extraction per orbit cycle.

---

### ✅ Toggle Red Alert

```clarity
(toggle-red-alert)
```

Only **FLEET-COMMANDER** can enable/disable red alert mode, pausing all mining expeditions.

---

### ✅ Update Sector Status

```clarity
(update-sector-status sector-id new-status)
```

Allows the **FLEET-COMMANDER** to set sector to `"operational"`, `"mining"` or `"maintenance"`.

---

## 🔍 Read-Only Queries

| Function                   | Description                                                         |
| -------------------------- | ------------------------------------------------------------------- |
| `get-sector-info`          | Fetches details of a mining sector                                  |
| `get-miner-expedition`     | Retrieves a miner's expedition data in a sector                     |
| `get-fleet-stats`          | Returns treasury, STX mined, and other stats                        |
| `get-operational-sectors`  | Lists sectors 1–3 and their states                                  |
| `calculate-resource-yield` | Calculates projected resources based on input cargo and orbit count |

---

## 🛑 Error Handling

NovaForge includes detailed system alerts:

| Code  | Meaning                                          |
| ----- | ------------------------------------------------ |
| `300` | Access Denied (only Fleet Commander allowed)     |
| `301` | Insufficient Fuel (not enough cargo or crystals) |
| `302` | Sector Offline or Unavailable                    |
| `303` | Minimum Cargo Requirement Not Met                |
| `304` | Invalid Coordinates                              |
| `305` | Sector Overload                                  |
| `306` | Cargo Locked (lock duration not met)             |
| `307` | Station Already Exists                           |

---

## 💡 Example Usage

### Deploying to Sector 2 with 5 STX

```clarity
(deploy-to-sector u2 u5000000)
```

---

### Returning Crystals for STX After Lock

```clarity
(return-from-sector u2 u3000000)
```

---

### Querying Fleet Stats

```clarity
(get-fleet-stats)
```

Response:

```clojure
{
  total-stx-mined: u20000000,
  federation-treasury: u500000,
  active-sectors: u3,
  red-alert: false
}
```

---

## 👨‍✈️ Governance

The contract is governed by the `FLEET-COMMANDER`, defined as the deploying account (`tx-sender`). This role is responsible for:

* Establishing sectors
* Toggling red alerts
* Updating operational statuses

---

## 🪐 Future Enhancements (Ideas)

* Dynamic yield rates based on sector performance
* NFT-based miner identities or stations
* Integration with planetary marketplaces for crystals/resources
* Cross-sector mining tournaments

---

## 📦 Deployment Notes

* Ensure contract deployment account is trusted (Fleet Commander)
* Monitor `red-alert` variable during contract updates
* Always maintain fewer than `MAX-SECTORS` to prevent deployment errors

---
