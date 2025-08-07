;; NovaForge - Galactic STX Mining Operations
;; Harnesses STX through interstellar mining expeditions

;; Fleet commander
(define-constant FLEET-COMMANDER tx-sender)

;; System alerts
(define-constant ERR-ACCESS-DENIED (err u300))
(define-constant ERR-INSUFFICIENT-FUEL (err u301))
(define-constant ERR-SECTOR-OFFLINE (err u302))
(define-constant ERR-MINIMUM-CARGO (err u303))
(define-constant ERR-INVALID-COORDINATES (err u304))
(define-constant ERR-SECTOR-OVERLOAD (err u305))
(define-constant ERR-CARGO-LOCKED (err u306))
(define-constant ERR-STATION-EXISTS (err u307))

;; Galactic constants
(define-constant MIN-CARGO-LOAD u1000000) ;; 1 STX minimum cargo
(define-constant FEDERATION-TAX u250) ;; 2.5% federation tax (basis points)
(define-constant MAX-SECTORS u10)
(define-constant HYPERSPACE-JUMPS u2100) ;; Blocks per hyperspace cycle

;; Fleet data
(define-data-var total-stx-mined uint u0)
(define-data-var federation-treasury uint u0)
(define-data-var active-sectors uint u0)
(define-data-var red-alert bool false)

;; Mining sectors
(define-map mining-sectors
  { sector-id: uint }
  {
    space-station: { version: (buff 1), hashbytes: (buff 32) },
    total-mined: uint,
    miners: uint,
    orbit-cycle: uint,
    operational-status: (string-ascii 20), ;; "operational", "mining", "maintenance"
    yield-rate: uint, ;; Basis points
    max-capacity: uint,
    lock-duration: uint,
    established-at: uint
  }
)

;; Miner expeditions
(define-map miner-expeditions
  { miner: principal, sector-id: uint }
  {
    cargo-contributed: uint,
    crystal-shares: uint,
    deployed-at: uint,
    last-extraction: uint,
    return-at: uint
  }
)

;; Sector performance metrics
(define-map sector-performance
  { sector-id: uint, orbit: uint }
  {
    resources-extracted: uint,
    total-mined: uint,
    actual-yield: uint
  }
)

;; Miner fleet totals
(define-map miner-fleet
  { miner: principal }
  {
    total-cargo: uint,
    total-crystals: uint,
    total-resources: uint
  }
)

;; Mission logs
(define-data-var last-mission-id uint u0)

;; Helper function to get current block height
(define-read-only (get-current-height)
  stacks-block-height
)

;; Crystal share calculations
(define-private (calculate-crystal-shares (cargo uint) (sector-total uint) (total-crystals uint))
  (if (is-eq total-crystals u0)
    cargo ;; First deployment gets 1:1 crystals
    (/ (* cargo total-crystals) sector-total)
  )
)

;; Establish a new mining sector
(define-public (establish-sector 
  (sector-id uint)
  (space-station { version: (buff 1), hashbytes: (buff 32) })
  (max-capacity uint)
  (lock-duration uint)
  (estimated-yield uint))
  (begin
    (asserts! (is-eq tx-sender FLEET-COMMANDER) ERR-ACCESS-DENIED)
    (asserts! (< (var-get active-sectors) MAX-SECTORS) ERR-SECTOR-OVERLOAD)
    (asserts! (is-none (map-get? mining-sectors { sector-id: sector-id })) ERR-STATION-EXISTS)
    
    (map-set mining-sectors
      { sector-id: sector-id }
      {
        space-station: space-station,
        total-mined: u0,
        miners: u0,
        orbit-cycle: u0,
        operational-status: "operational",
        yield-rate: estimated-yield,
        max-capacity: max-capacity,
        lock-duration: lock-duration,
        established-at: stacks-block-height
      }
    )
    
    (var-set active-sectors (+ (var-get active-sectors) u1))
    (ok sector-id)
  )
)

;; Deploy to specific sector
(define-public (deploy-to-sector (sector-id uint) (cargo uint))
  (let (
    (sector (unwrap! (map-get? mining-sectors { sector-id: sector-id }) ERR-SECTOR-OFFLINE))
    (miner-exp (default-to 
      { cargo-contributed: u0, crystal-shares: u0, deployed-at: u0, last-extraction: u0, return-at: u0 }
      (map-get? miner-expeditions { miner: tx-sender, sector-id: sector-id })))
    (current-crystals (calculate-crystal-shares cargo (get total-mined sector) (get total-mined sector)))
    (current-height stacks-block-height)
  )
    (asserts! (not (var-get red-alert)) ERR-ACCESS-DENIED)
    (asserts! (>= cargo MIN-CARGO-LOAD) ERR-MINIMUM-CARGO)
    (asserts! (is-eq (get operational-status sector) "operational") ERR-SECTOR-OFFLINE)
    (asserts! (<= (+ (get total-mined sector) cargo) (get max-capacity sector)) ERR-SECTOR-OVERLOAD)
    
    ;; Transfer STX from miner
    (try! (stx-transfer? cargo tx-sender (as-contract tx-sender)))
    
    ;; Update sector data
    (map-set mining-sectors
      { sector-id: sector-id }
      (merge sector {
        total-mined: (+ (get total-mined sector) cargo),
        miners: (if (is-eq (get cargo-contributed miner-exp) u0) 
                 (+ (get miners sector) u1)
                 (get miners sector))
      })
    )
    
    ;; Update miner expedition
    (map-set miner-expeditions
      { miner: tx-sender, sector-id: sector-id }
      {
        cargo-contributed: (+ (get cargo-contributed miner-exp) cargo),
        crystal-shares: (+ (get crystal-shares miner-exp) current-crystals),
        deployed-at: (if (is-eq (get cargo-contributed miner-exp) u0) current-height (get deployed-at miner-exp)),
        last-extraction: current-height,
        return-at: (+ current-height (* (get lock-duration sector) HYPERSPACE-JUMPS))
      }
    )
    
    ;; Update fleet totals
    (var-set total-stx-mined (+ (var-get total-stx-mined) cargo))
    
    (ok current-crystals)
  )
)

;; Auto-deploy - finds optimal sector
(define-public (auto-deploy (cargo uint))
  (let (
    (optimal-sector (find-optimal-sector))
  )
    (asserts! (is-some optimal-sector) ERR-SECTOR-OFFLINE)
    (deploy-to-sector (unwrap-panic optimal-sector) cargo)
  )
)

;; Find optimal mining sector
(define-private (find-optimal-sector)
  (let (
    (sector-1 (map-get? mining-sectors { sector-id: u1 }))
    (sector-2 (map-get? mining-sectors { sector-id: u2 }))
    (sector-3 (map-get? mining-sectors { sector-id: u3 }))
  )
    (if (and (is-some sector-1) 
             (is-eq (get operational-status (unwrap-panic sector-1)) "operational")
             (< (get total-mined (unwrap-panic sector-1)) (get max-capacity (unwrap-panic sector-1))))
      (some u1)
      (if (and (is-some sector-2) 
               (is-eq (get operational-status (unwrap-panic sector-2)) "operational")
               (< (get total-mined (unwrap-panic sector-2)) (get max-capacity (unwrap-panic sector-2))))
        (some u2)
        (if (and (is-some sector-3) 
                 (is-eq (get operational-status (unwrap-panic sector-3)) "operational")
                 (< (get total-mined (unwrap-panic sector-3)) (get max-capacity (unwrap-panic sector-3))))
          (some u3)
          none
        )
      )
    )
  )
)

;; Return from sector (after lock period)
(define-public (return-from-sector (sector-id uint) (crystals-to-convert uint))
  (let (
    (sector (unwrap! (map-get? mining-sectors { sector-id: sector-id }) ERR-SECTOR-OFFLINE))
    (miner-exp (unwrap! (map-get? miner-expeditions { miner: tx-sender, sector-id: sector-id }) ERR-INSUFFICIENT-FUEL))
    (return-amount (/ (* crystals-to-convert (get total-mined sector)) (get total-mined sector)))
    (fed-tax-amount (/ (* return-amount FEDERATION-TAX) u10000))
    (miner-amount (- return-amount fed-tax-amount))
  )
    (asserts! (>= stacks-block-height (get return-at miner-exp)) ERR-CARGO-LOCKED)
    (asserts! (>= (get crystal-shares miner-exp) crystals-to-convert) ERR-INSUFFICIENT-FUEL)
    (asserts! (is-eq (get operational-status sector) "operational") ERR-SECTOR-OFFLINE)
    
    ;; Update miner expedition
    (map-set miner-expeditions
      { miner: tx-sender, sector-id: sector-id }
      (merge miner-exp {
        cargo-contributed: (- (get cargo-contributed miner-exp) return-amount),
        crystal-shares: (- (get crystal-shares miner-exp) crystals-to-convert)
      })
    )
    
    ;; Update sector
    (map-set mining-sectors
      { sector-id: sector-id }
      (merge sector {
        total-mined: (- (get total-mined sector) return-amount)
      })
    )
    
    ;; Transfer STX to miner and collect tax
    (try! (as-contract (stx-transfer? miner-amount tx-sender tx-sender)))
    (var-set federation-treasury (+ (var-get federation-treasury) fed-tax-amount))
    (var-set total-stx-mined (- (var-get total-stx-mined) return-amount))
    
    (ok miner-amount)
  )
)

;; Extract resources from mining
(define-public (extract-resources (sector-id uint))
  (let (
    (sector (unwrap! (map-get? mining-sectors { sector-id: sector-id }) ERR-SECTOR-OFFLINE))
    (miner-exp (unwrap! (map-get? miner-expeditions { miner: tx-sender, sector-id: sector-id }) ERR-INSUFFICIENT-FUEL))
    (estimated-resources (/ (* (get cargo-contributed miner-exp) (get yield-rate sector)) u10000))
  )
    ;; Update last extraction
    (map-set miner-expeditions
      { miner: tx-sender, sector-id: sector-id }
      (merge miner-exp { last-extraction: stacks-block-height })
    )
    
    (ok estimated-resources)
  )
)

;; Admin function to update sector status
(define-public (update-sector-status (sector-id uint) (new-status (string-ascii 20)))
  (let (
    (sector (unwrap! (map-get? mining-sectors { sector-id: sector-id }) ERR-SECTOR-OFFLINE))
  )
    (asserts! (is-eq tx-sender FLEET-COMMANDER) ERR-ACCESS-DENIED)
    
    (map-set mining-sectors
      { sector-id: sector-id }
      (merge sector { operational-status: new-status })
    )
    
    (ok true)
  )
)

;; Red alert toggle
(define-public (toggle-red-alert)
  (begin
    (asserts! (is-eq tx-sender FLEET-COMMANDER) ERR-ACCESS-DENIED)
    (var-set red-alert (not (var-get red-alert)))
    (ok (var-get red-alert))
  )
)

;; Read-only functions

;; Get sector information
(define-read-only (get-sector-info (sector-id uint))
  (map-get? mining-sectors { sector-id: sector-id })
)

;; Get miner expedition information
(define-read-only (get-miner-expedition (miner principal) (sector-id uint))
  (map-get? miner-expeditions { miner: miner, sector-id: sector-id })
)

;; Get fleet stats
(define-read-only (get-fleet-stats)
  {
    total-stx-mined: (var-get total-stx-mined),
    active-sectors: (var-get active-sectors),
    federation-treasury: (var-get federation-treasury),
    red-alert: (var-get red-alert)
  }
)

;; Calculate potential resource yield
(define-read-only (calculate-resource-yield (sector-id uint) (cargo uint) (orbits uint))
  (let (
    (sector (unwrap! (map-get? mining-sectors { sector-id: sector-id }) ERR-SECTOR-OFFLINE))
    (annual-resources (/ (* cargo (get yield-rate sector)) u10000))
    (orbit-resources (/ (* annual-resources orbits) u26))
  )
    (ok orbit-resources)
  )
)

;; Get all operational sectors
(define-read-only (get-operational-sectors)
  {
    sector-1: (map-get? mining-sectors { sector-id: u1 }),
    sector-2: (map-get? mining-sectors { sector-id: u2 }),
    sector-3: (map-get? mining-sectors { sector-id: u3 })
  }
)