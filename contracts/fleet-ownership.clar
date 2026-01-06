;; Micro-Transport Fleet Ownership System
;; Enables fractional ownership of tricycles and minibuses with transparent profit sharing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-shares (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-vehicle-exists (err u104))
(define-constant err-no-shares (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-invalid-vehicle-type (err u107))
(define-constant err-no-profits (err u108))
(define-constant err-transfer-failed (err u109))
(define-constant err-already-owner (err u110))

;; Data Variables
(define-data-var vehicle-nonce uint u0)
(define-data-var total-vehicles uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee
(define-data-var accumulated-platform-fees uint u0)

;; Vehicle Types
(define-constant vehicle-type-tricycle u1)
(define-constant vehicle-type-minibus u2)
(define-constant vehicle-type-motorcycle u3)
(define-constant vehicle-type-van u4)

;; Data Maps
(define-map vehicles
  { vehicle-id: uint }
  {
    vehicle-type: uint,
    model-name: (string-ascii 50),
    purchase-price: uint,
    total-shares: uint,
    available-shares: uint,
    accumulated-revenue: uint,
    maintenance-costs: uint,
    operational-expenses: uint,
    registration-block: uint,
    is-active: bool,
    total-trips: uint,
    last-revenue-block: uint
  }
)

(define-map ownership-records
  { investor: principal, vehicle-id: uint }
  {
    shares-owned: uint,
    initial-investment: uint,
    total-claimed: uint,
    last-claim-block: uint,
    purchase-block: uint
  }
)

(define-map investor-portfolio
  { investor: principal }
  {
    total-vehicles: uint,
    total-invested: uint,
    total-claimed: uint,
    active-vehicles: uint
  }
)

(define-map vehicle-revenue-pool
  { vehicle-id: uint }
  {
    total-pool: uint,
    distributed: uint,
    pending: uint,
    last-distribution-block: uint
  }
)

(define-map operator-registry
  { operator: principal }
  {
    assigned-vehicles: uint,
    total-revenue-recorded: uint,
    registration-block: uint,
    is-active: bool
  }
)

;; Private Functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-private (calculate-share-percentage (shares uint) (total-shares uint))
  (if (is-eq total-shares u0)
    u0
    (/ (* shares u10000) total-shares)
  )
)

(define-private (validate-vehicle-type (vehicle-type uint))
  (or 
    (is-eq vehicle-type vehicle-type-tricycle)
    (or
      (is-eq vehicle-type vehicle-type-minibus)
      (or
        (is-eq vehicle-type vehicle-type-motorcycle)
        (is-eq vehicle-type vehicle-type-van)
      )
    )
  )
)

(define-private (update-investor-portfolio (investor principal) (investment uint))
  (let
    (
      (current-portfolio (default-to
        { total-vehicles: u0, total-invested: u0, total-claimed: u0, active-vehicles: u0 }
        (map-get? investor-portfolio { investor: investor })
      ))
    )
    (map-set investor-portfolio
      { investor: investor }
      {
        total-vehicles: (+ (get total-vehicles current-portfolio) u1),
        total-invested: (+ (get total-invested current-portfolio) investment),
        total-claimed: (get total-claimed current-portfolio),
        active-vehicles: (+ (get active-vehicles current-portfolio) u1)
      }
    )
  )
)

;; Public Functions

;; Register a new vehicle in the fleet
(define-public (register-vehicle 
  (vehicle-type uint)
  (model-name (string-ascii 50))
  (purchase-price uint)
  (total-shares uint)
)
  (let
    (
      (new-vehicle-id (+ (var-get vehicle-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> purchase-price u0) err-invalid-amount)
    (asserts! (> total-shares u0) err-invalid-amount)
    (asserts! (validate-vehicle-type vehicle-type) err-invalid-vehicle-type)
    (asserts! (is-none (map-get? vehicles { vehicle-id: new-vehicle-id })) err-vehicle-exists)
    
    (map-set vehicles
      { vehicle-id: new-vehicle-id }
      {
        vehicle-type: vehicle-type,
        model-name: model-name,
        purchase-price: purchase-price,
        total-shares: total-shares,
        available-shares: total-shares,
        accumulated-revenue: u0,
        maintenance-costs: u0,
        operational-expenses: u0,
        registration-block: stacks-block-height,
        is-active: true,
        total-trips: u0,
        last-revenue-block: u0
      }
    )
    
    (map-set vehicle-revenue-pool
      { vehicle-id: new-vehicle-id }
      {
        total-pool: u0,
        distributed: u0,
        pending: u0,
        last-distribution-block: u0
      }
    )
    
    (var-set vehicle-nonce new-vehicle-id)
    (var-set total-vehicles (+ (var-get total-vehicles) u1))
    (ok new-vehicle-id)
  )
)

;; Purchase shares in a vehicle
(define-public (purchase-shares (vehicle-id uint) (shares uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (share-price (/ (get purchase-price vehicle) (get total-shares vehicle)))
      (total-cost (* shares share-price))
      (existing-ownership (map-get? ownership-records { investor: tx-sender, vehicle-id: vehicle-id }))
    )
    (asserts! (> shares u0) err-invalid-amount)
    (asserts! (>= (get available-shares vehicle) shares) err-insufficient-shares)
    (asserts! (get is-active vehicle) err-not-found)
    
    (if (is-some existing-ownership)
      (let
        (
          (current-record (unwrap-panic existing-ownership))
        )
        (map-set ownership-records
          { investor: tx-sender, vehicle-id: vehicle-id }
          {
            shares-owned: (+ (get shares-owned current-record) shares),
            initial-investment: (+ (get initial-investment current-record) total-cost),
            total-claimed: (get total-claimed current-record),
            last-claim-block: (get last-claim-block current-record),
            purchase-block: (get purchase-block current-record)
          }
        )
      )
      (begin
        (map-set ownership-records
          { investor: tx-sender, vehicle-id: vehicle-id }
          {
            shares-owned: shares,
            initial-investment: total-cost,
            total-claimed: u0,
            last-claim-block: stacks-block-height,
            purchase-block: stacks-block-height
          }
        )
        (update-investor-portfolio tx-sender total-cost)
      )
    )
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle { available-shares: (- (get available-shares vehicle) shares) })
    )
    
    (ok true)
  )
)

;; Record daily revenue for a vehicle
(define-public (record-revenue (vehicle-id uint) (revenue-amount uint) (trips uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (platform-fee (calculate-platform-fee revenue-amount))
      (net-revenue (- revenue-amount platform-fee))
      (revenue-pool (unwrap! (map-get? vehicle-revenue-pool { vehicle-id: vehicle-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> revenue-amount u0) err-invalid-amount)
    (asserts! (get is-active vehicle) err-not-found)
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle {
        accumulated-revenue: (+ (get accumulated-revenue vehicle) revenue-amount),
        total-trips: (+ (get total-trips vehicle) trips),
        last-revenue-block: stacks-block-height
      })
    )
    
    (map-set vehicle-revenue-pool
      { vehicle-id: vehicle-id }
      {
        total-pool: (+ (get total-pool revenue-pool) net-revenue),
        distributed: (get distributed revenue-pool),
        pending: (+ (get pending revenue-pool) net-revenue),
        last-distribution-block: (get last-distribution-block revenue-pool)
      }
    )
    
    (var-set accumulated-platform-fees (+ (var-get accumulated-platform-fees) platform-fee))
    (ok net-revenue)
  )
)

;; Claim accumulated profits
(define-public (claim-profits (vehicle-id uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (ownership (unwrap! (map-get? ownership-records { investor: tx-sender, vehicle-id: vehicle-id }) err-no-shares))
      (revenue-pool (unwrap! (map-get? vehicle-revenue-pool { vehicle-id: vehicle-id }) err-not-found))
      (share-percentage (calculate-share-percentage (get shares-owned ownership) (get total-shares vehicle)))
      (claimable-amount (/ (* (get pending revenue-pool) share-percentage) u10000))
      (portfolio (unwrap! (map-get? investor-portfolio { investor: tx-sender }) err-not-found))
    )
    (asserts! (> claimable-amount u0) err-no-profits)
    (asserts! (get is-active vehicle) err-not-found)
    
    (map-set ownership-records
      { investor: tx-sender, vehicle-id: vehicle-id }
      (merge ownership {
        total-claimed: (+ (get total-claimed ownership) claimable-amount),
        last-claim-block: stacks-block-height
      })
    )
    
    (map-set vehicle-revenue-pool
      { vehicle-id: vehicle-id }
      (merge revenue-pool {
        distributed: (+ (get distributed revenue-pool) claimable-amount),
        pending: (- (get pending revenue-pool) claimable-amount),
        last-distribution-block: stacks-block-height
      })
    )
    
    (map-set investor-portfolio
      { investor: tx-sender }
      (merge portfolio {
        total-claimed: (+ (get total-claimed portfolio) claimable-amount)
      })
    )
    
    (ok claimable-amount)
  )
)

;; Transfer shares to another investor
(define-public (transfer-shares (vehicle-id uint) (recipient principal) (shares uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (sender-ownership (unwrap! (map-get? ownership-records { investor: tx-sender, vehicle-id: vehicle-id }) err-no-shares))
      (recipient-ownership (map-get? ownership-records { investor: recipient, vehicle-id: vehicle-id }))
      (share-value (/ (* (get purchase-price vehicle) shares) (get total-shares vehicle)))
    )
    (asserts! (> shares u0) err-invalid-amount)
    (asserts! (>= (get shares-owned sender-ownership) shares) err-insufficient-shares)
    (asserts! (not (is-eq tx-sender recipient)) err-invalid-amount)
    (asserts! (get is-active vehicle) err-not-found)
    
    (map-set ownership-records
      { investor: tx-sender, vehicle-id: vehicle-id }
      (merge sender-ownership {
        shares-owned: (- (get shares-owned sender-ownership) shares)
      })
    )
    
    (if (is-some recipient-ownership)
      (let
        (
          (current-recipient-record (unwrap-panic recipient-ownership))
        )
        (map-set ownership-records
          { investor: recipient, vehicle-id: vehicle-id }
          (merge current-recipient-record {
            shares-owned: (+ (get shares-owned current-recipient-record) shares),
            initial-investment: (+ (get initial-investment current-recipient-record) share-value)
          })
        )
      )
      (begin
        (map-set ownership-records
          { investor: recipient, vehicle-id: vehicle-id }
          {
            shares-owned: shares,
            initial-investment: share-value,
            total-claimed: u0,
            last-claim-block: stacks-block-height,
            purchase-block: stacks-block-height
          }
        )
        (update-investor-portfolio recipient share-value)
      )
    )
    
    (ok true)
  )
)

;; Update maintenance costs
(define-public (update-maintenance-cost (vehicle-id uint) (cost uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> cost u0) err-invalid-amount)
    (asserts! (get is-active vehicle) err-not-found)
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle {
        maintenance-costs: (+ (get maintenance-costs vehicle) cost)
      })
    )
    (ok true)
  )
)

;; Update operational expenses
(define-public (update-operational-expenses (vehicle-id uint) (expense uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> expense u0) err-invalid-amount)
    (asserts! (get is-active vehicle) err-not-found)
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle {
        operational-expenses: (+ (get operational-expenses vehicle) expense)
      })
    )
    (ok true)
  )
)

;; Deactivate a vehicle
(define-public (deactivate-vehicle (vehicle-id uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle { is-active: false })
    )
    (ok true)
  )
)

;; Register an operator
(define-public (register-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? operator-registry { operator: operator })) err-already-owner)
    
    (map-set operator-registry
      { operator: operator }
      {
        assigned-vehicles: u0,
        total-revenue-recorded: u0,
        registration-block: stacks-block-height,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Read-Only Functions

;; Get vehicle details
(define-read-only (get-vehicle-details (vehicle-id uint))
  (ok (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
)

;; Get ownership information
(define-read-only (get-ownership (investor principal) (vehicle-id uint))
  (ok (unwrap! (map-get? ownership-records { investor: investor, vehicle-id: vehicle-id }) err-no-shares))
)

;; Calculate claimable profit for an investor
(define-read-only (calculate-claimable-profit (investor principal) (vehicle-id uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (ownership (unwrap! (map-get? ownership-records { investor: investor, vehicle-id: vehicle-id }) err-no-shares))
      (revenue-pool (unwrap! (map-get? vehicle-revenue-pool { vehicle-id: vehicle-id }) err-not-found))
      (share-percentage (calculate-share-percentage (get shares-owned ownership) (get total-shares vehicle)))
    )
    (ok (/ (* (get pending revenue-pool) share-percentage) u10000))
  )
)

;; Get total fleet value
(define-read-only (get-total-fleet-value)
  (ok (var-get total-vehicles))
)

;; Get investor portfolio
(define-read-only (get-investor-portfolio (investor principal))
  (ok (unwrap! (map-get? investor-portfolio { investor: investor }) err-not-found))
)

;; Get vehicle revenue pool
(define-read-only (get-vehicle-revenue-pool (vehicle-id uint))
  (ok (unwrap! (map-get? vehicle-revenue-pool { vehicle-id: vehicle-id }) err-not-found))
)

;; Calculate vehicle ROI
(define-read-only (get-vehicle-roi (vehicle-id uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (total-costs (+ (get purchase-price vehicle) (+ (get maintenance-costs vehicle) (get operational-expenses vehicle))))
      (revenue (get accumulated-revenue vehicle))
    )
    (if (is-eq total-costs u0)
      (ok u0)
      (ok (/ (* (- revenue total-costs) u100) total-costs))
    )
  )
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  (ok {
    total-vehicles: (var-get total-vehicles),
    platform-fee-percentage: (var-get platform-fee-percentage),
    accumulated-fees: (var-get accumulated-platform-fees)
  })
)

;; Get operator details
(define-read-only (get-operator-details (operator principal))
  (ok (unwrap! (map-get? operator-registry { operator: operator }) err-not-found))
)

;; Get share price for a vehicle
(define-read-only (get-share-price (vehicle-id uint))
  (let
    (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
    )
    (ok (/ (get purchase-price vehicle) (get total-shares vehicle)))
  )
)

;; title: fleet-ownership
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

