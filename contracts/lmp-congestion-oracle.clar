;; lmp-congestion-oracle.clar
;; Streams node LMPs and congestion components for grid pricing transparency

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-invalid-node (err u102))
(define-constant err-invalid-price (err u103))
(define-constant err-stale-data (err u104))
(define-constant err-node-not-found (err u105))
(define-constant err-already-exists (err u106))

;; Maximum allowed age for price data (in blocks)
(define-constant max-data-age u144) ;; ~24 hours assuming 10-minute blocks

;; Data Variables
(define-data-var oracle-operators (list 10 principal) (list))
(define-data-var total-nodes uint u0)
(define-data-var emergency-halt bool false)

;; Data Maps
;; Store LMP data per node
(define-map lmp-data
  { node-id: (string-ascii 64) }
  {
    energy-component: uint,
    congestion-component: uint,
    loss-component: uint,
    total-lmp: uint,
    timestamp: uint,
    block-height: uint,
    reporter: principal
  }
)

;; Track node metadata
(define-map node-registry
  { node-id: (string-ascii 64) }
  {
    location: (string-ascii 128),
    zone: (string-ascii 32),
    active: bool,
    created-at: uint
  }
)

;; Historical congestion tracking (last 10 readings per node)
(define-map congestion-history
  { node-id: (string-ascii 64), index: uint }
  {
    congestion-component: uint,
    timestamp: uint,
    block-height: uint
  }
)

;; Track history index per node
(define-map history-index
  { node-id: (string-ascii 64) }
  { current-index: uint }
)

;; Authorization checks
(define-read-only (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-read-only (is-oracle-operator (operator principal))
  (is-some (index-of (var-get oracle-operators) operator))
)

;; Public Functions - Oracle Management

;; Add oracle operator (owner only)
(define-public (add-oracle-operator (operator principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (not (is-oracle-operator operator)) err-already-exists)
    (var-set oracle-operators (unwrap-panic (as-max-len? (append (var-get oracle-operators) operator) u10)))
    (ok true)
  )
)

;; Remove oracle operator (owner only)
(define-public (remove-oracle-operator (operator principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (var-set oracle-operators (filter is-not-operator (var-get oracle-operators)))
    (ok true)
  )
)

;; Helper function for filter
(define-private (is-not-operator (op principal))
  (not (is-eq op tx-sender))
)

;; Register a new grid node
(define-public (register-node (node-id (string-ascii 64)) (location (string-ascii 128)) (zone (string-ascii 32)))
  (begin
    (asserts! (or (is-contract-owner) (is-oracle-operator tx-sender)) err-unauthorized)
    (asserts! (is-none (map-get? node-registry { node-id: node-id })) err-already-exists)
    (map-set node-registry
      { node-id: node-id }
      {
        location: location,
        zone: zone,
        active: true,
        created-at: burn-block-height
      }
    )
    (map-set history-index { node-id: node-id } { current-index: u0 })
    (var-set total-nodes (+ (var-get total-nodes) u1))
    (ok true)
  )
)

;; Deactivate a node
(define-public (deactivate-node (node-id (string-ascii 64)))
  (let
    (
      (node-data (unwrap! (map-get? node-registry { node-id: node-id }) err-node-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (map-set node-registry
      { node-id: node-id }
      (merge node-data { active: false })
    )
    (ok true)
  )
)

;; Submit LMP data (oracle operators only)
(define-public (submit-lmp-data
  (node-id (string-ascii 64))
  (energy-component uint)
  (congestion-component uint)
  (loss-component uint)
  (timestamp uint))
  (let
    (
      (total-lmp (+ (+ energy-component congestion-component) loss-component))
      (node-info (unwrap! (map-get? node-registry { node-id: node-id }) err-invalid-node))
      (hist-idx (default-to { current-index: u0 } (map-get? history-index { node-id: node-id })))
      (next-index (mod (+ (get current-index hist-idx) u1) u10))
    )
    (asserts! (not (var-get emergency-halt)) err-unauthorized)
    (asserts! (or (is-contract-owner) (is-oracle-operator tx-sender)) err-unauthorized)
    (asserts! (get active node-info) err-invalid-node)
    (asserts! (> total-lmp u0) err-invalid-price)
    
    ;; Store current LMP data
    (map-set lmp-data
      { node-id: node-id }
      {
        energy-component: energy-component,
        congestion-component: congestion-component,
        loss-component: loss-component,
        total-lmp: total-lmp,
        timestamp: timestamp,
        block-height: burn-block-height,
        reporter: tx-sender
      }
    )
    
    ;; Store in congestion history
    (map-set congestion-history
      { node-id: node-id, index: next-index }
      {
        congestion-component: congestion-component,
        timestamp: timestamp,
        block-height: burn-block-height
      }
    )
    
    ;; Update history index
    (map-set history-index
      { node-id: node-id }
      { current-index: next-index }
    )
    
    (ok total-lmp)
  )
)

;; Emergency halt (owner only)
(define-public (toggle-emergency-halt)
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (var-set emergency-halt (not (var-get emergency-halt)))
    (ok (var-get emergency-halt))
  )
)

;; Read-only Functions

;; Get current LMP data for a node
(define-read-only (get-lmp-data (node-id (string-ascii 64)))
  (ok (map-get? lmp-data { node-id: node-id }))
)

;; Get node information
(define-read-only (get-node-info (node-id (string-ascii 64)))
  (ok (map-get? node-registry { node-id: node-id }))
)

;; Check if data is fresh (within max-data-age blocks)
(define-read-only (is-data-fresh (node-id (string-ascii 64)))
  (match (map-get? lmp-data { node-id: node-id })
    lmp-record
      (ok (<= (- burn-block-height (get block-height lmp-record)) max-data-age))
    (ok false)
  )
)

;; Get congestion component only
(define-read-only (get-congestion-component (node-id (string-ascii 64)))
  (match (map-get? lmp-data { node-id: node-id })
    lmp-record
      (ok (some (get congestion-component lmp-record)))
    (ok none)
  )
)

;; Get historical congestion data point
(define-read-only (get-congestion-history (node-id (string-ascii 64)) (index uint))
  (ok (map-get? congestion-history { node-id: node-id, index: index }))
)

;; Calculate average congestion over last N readings (up to 10)
(define-read-only (get-average-congestion (node-id (string-ascii 64)) (readings uint))
  (let
    (
      (limited-readings (if (<= readings u10) readings u10))
      (sum-0 (get-congestion-at-index node-id u0))
      (sum-1 (+ sum-0 (get-congestion-at-index node-id u1)))
      (sum-2 (+ sum-1 (get-congestion-at-index node-id u2)))
      (sum-3 (+ sum-2 (get-congestion-at-index node-id u3)))
      (sum-4 (+ sum-3 (get-congestion-at-index node-id u4)))
      (sum-5 (+ sum-4 (get-congestion-at-index node-id u5)))
      (sum-6 (+ sum-5 (get-congestion-at-index node-id u6)))
      (sum-7 (+ sum-6 (get-congestion-at-index node-id u7)))
      (sum-8 (+ sum-7 (get-congestion-at-index node-id u8)))
      (sum-9 (+ sum-8 (get-congestion-at-index node-id u9)))
    )
    (ok (if (> limited-readings u0) (/ sum-9 limited-readings) u0))
  )
)

;; Helper to get congestion at specific index
(define-private (get-congestion-at-index (node-id (string-ascii 64)) (index uint))
  (match (map-get? congestion-history { node-id: node-id, index: index })
    hist-record (get congestion-component hist-record)
    u0
  )
)

;; Get total registered nodes
(define-read-only (get-total-nodes)
  (ok (var-get total-nodes))
)

;; Get oracle operators list
(define-read-only (get-oracle-operators)
  (ok (var-get oracle-operators))
)

;; Get emergency halt status
(define-read-only (get-emergency-halt-status)
  (ok (var-get emergency-halt))
)

