;; rebate-settlement.clar
;; Computes per-session rebates vs baseline tariff for EV charging during grid congestion

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-unauthorized (err u201))
(define-constant err-invalid-session (err u202))
(define-constant err-session-exists (err u203))
(define-constant err-session-not-found (err u204))
(define-constant err-already-settled (err u205))
(define-constant err-invalid-amount (err u206))
(define-constant err-insufficient-funds (err u207))
(define-constant err-invalid-operator (err u208))

;; Baseline tariff in micro-units (per kWh)
(define-constant baseline-tariff-rate u50000) ;; $0.05 per kWh

;; Rebate calculation constants
(define-constant congestion-threshold u100000) ;; Threshold above which rebates apply
(define-constant rebate-rate-percentage u70) ;; 70% rebate on excess congestion cost

;; Data Variables
(define-data-var authorized-operators (list 20 principal) (list))
(define-data-var total-sessions uint u0)
(define-data-var total-rebates-paid uint u0)
(define-data-var contract-balance uint u0)
(define-data-var paused bool false)

;; Data Maps

;; Store charging session details
(define-map charging-sessions
  { session-id: (string-ascii 64) }
  {
    fleet-operator: principal,
    node-id: (string-ascii 64),
    energy-consumed: uint, ;; in kWh (micro-units)
    actual-cost: uint,
    baseline-cost: uint,
    congestion-cost: uint,
    rebate-amount: uint,
    settled: bool,
    start-time: uint,
    end-time: uint,
    created-at: uint
  }
)

;; Track total rebates per fleet operator
(define-map operator-rebates
  { operator: principal }
  {
    total-sessions: uint,
    total-rebates: uint,
    last-claim: uint
  }
)

;; Track rebate claims
(define-map rebate-claims
  { session-id: (string-ascii 64) }
  {
    claimed-by: principal,
    claimed-at: uint,
    amount: uint
  }
)

;; Fleet operator registry
(define-map fleet-registry
  { operator: principal }
  {
    name: (string-ascii 128),
    active: bool,
    registered-at: uint
  }
)

;; Authorization Functions

(define-read-only (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-read-only (is-authorized-operator (operator principal))
  (is-some (index-of (var-get authorized-operators) operator))
)

;; Public Functions - Fleet Management

;; Register fleet operator
(define-public (register-fleet-operator (operator principal) (name (string-ascii 128)))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (is-none (map-get? fleet-registry { operator: operator })) err-invalid-operator)
    (map-set fleet-registry
      { operator: operator }
      {
        name: name,
        active: true,
        registered-at: burn-block-height
      }
    )
    (var-set authorized-operators 
      (unwrap-panic (as-max-len? (append (var-get authorized-operators) operator) u20)))
    (ok true)
  )
)

;; Deactivate fleet operator
(define-public (deactivate-fleet-operator (operator principal))
  (let
    (
      (fleet-data (unwrap! (map-get? fleet-registry { operator: operator }) err-invalid-operator))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (map-set fleet-registry
      { operator: operator }
      (merge fleet-data { active: false })
    )
    (ok true)
  )
)

;; Public Functions - Session Management

;; Record charging session and calculate rebate
(define-public (record-charging-session
  (session-id (string-ascii 64))
  (fleet-operator principal)
  (node-id (string-ascii 64))
  (energy-consumed uint)
  (actual-cost uint)
  (congestion-cost uint)
  (start-time uint)
  (end-time uint))
  (let
    (
      (baseline-cost (* energy-consumed baseline-tariff-rate))
      (excess-congestion (if (> congestion-cost congestion-threshold)
                           (- congestion-cost congestion-threshold)
                           u0))
      (rebate-amount (/ (* excess-congestion rebate-rate-percentage) u100))
      (fleet-info (unwrap! (map-get? fleet-registry { operator: fleet-operator }) err-invalid-operator))
    )
    (asserts! (not (var-get paused)) err-unauthorized)
    (asserts! (or (is-contract-owner) (is-authorized-operator tx-sender)) err-unauthorized)
    (asserts! (get active fleet-info) err-invalid-operator)
    (asserts! (is-none (map-get? charging-sessions { session-id: session-id })) err-session-exists)
    (asserts! (> energy-consumed u0) err-invalid-amount)
    (asserts! (> actual-cost u0) err-invalid-amount)
    
    ;; Store session data
    (map-set charging-sessions
      { session-id: session-id }
      {
        fleet-operator: fleet-operator,
        node-id: node-id,
        energy-consumed: energy-consumed,
        actual-cost: actual-cost,
        baseline-cost: baseline-cost,
        congestion-cost: congestion-cost,
        rebate-amount: rebate-amount,
        settled: false,
        start-time: start-time,
        end-time: end-time,
        created-at: burn-block-height
      }
    )
    
    ;; Update operator statistics
    (match (map-get? operator-rebates { operator: fleet-operator })
      existing-data
        (map-set operator-rebates
          { operator: fleet-operator }
          {
            total-sessions: (+ (get total-sessions existing-data) u1),
            total-rebates: (+ (get total-rebates existing-data) rebate-amount),
            last-claim: (get last-claim existing-data)
          }
        )
      (map-set operator-rebates
        { operator: fleet-operator }
        {
          total-sessions: u1,
          total-rebates: rebate-amount,
          last-claim: u0
        }
      )
    )
    
    (var-set total-sessions (+ (var-get total-sessions) u1))
    (ok rebate-amount)
  )
)

;; Settle rebate for a session
(define-public (settle-rebate (session-id (string-ascii 64)))
  (let
    (
      (session-data (unwrap! (map-get? charging-sessions { session-id: session-id }) err-session-not-found))
      (rebate-amt (get rebate-amount session-data))
    )
    (asserts! (not (var-get paused)) err-unauthorized)
    (asserts! (not (get settled session-data)) err-already-settled)
    (asserts! (is-eq tx-sender (get fleet-operator session-data)) err-unauthorized)
    (asserts! (>= (var-get contract-balance) rebate-amt) err-insufficient-funds)
    
    ;; Mark session as settled
    (map-set charging-sessions
      { session-id: session-id }
      (merge session-data { settled: true })
    )
    
    ;; Record claim
    (map-set rebate-claims
      { session-id: session-id }
      {
        claimed-by: tx-sender,
        claimed-at: burn-block-height,
        amount: rebate-amt
      }
    )
    
    ;; Update operator rebate tracking
    (match (map-get? operator-rebates { operator: tx-sender })
      op-data
        (map-set operator-rebates
          { operator: tx-sender }
          (merge op-data { last-claim: burn-block-height })
        )
      false
    )
    
    ;; Update contract state
    (var-set contract-balance (- (var-get contract-balance) rebate-amt))
    (var-set total-rebates-paid (+ (var-get total-rebates-paid) rebate-amt))
    
    (ok rebate-amt)
  )
)

;; Deposit funds to contract (owner or authorized operators)
(define-public (deposit-funds (amount uint))
  (begin
    (asserts! (or (is-contract-owner) (is-authorized-operator tx-sender)) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok true)
  )
)

;; Withdraw funds (owner only)
(define-public (withdraw-funds (amount uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (var-get contract-balance) amount) err-insufficient-funds)
    (var-set contract-balance (- (var-get contract-balance) amount))
    (ok true)
  )
)

;; Pause/unpause contract (owner only)
(define-public (toggle-pause)
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (var-set paused (not (var-get paused)))
    (ok (var-get paused))
  )
)

;; Read-only Functions

;; Get session details
(define-read-only (get-session-details (session-id (string-ascii 64)))
  (ok (map-get? charging-sessions { session-id: session-id }))
)

;; Get operator rebate summary
(define-read-only (get-operator-rebates (operator principal))
  (ok (map-get? operator-rebates { operator: operator }))
)

;; Get fleet operator info
(define-read-only (get-fleet-info (operator principal))
  (ok (map-get? fleet-registry { operator: operator }))
)

;; Check if session is settled
(define-read-only (is-session-settled (session-id (string-ascii 64)))
  (match (map-get? charging-sessions { session-id: session-id })
    session-data
      (ok (get settled session-data))
    (ok false)
  )
)

;; Get rebate claim details
(define-read-only (get-claim-details (session-id (string-ascii 64)))
  (ok (map-get? rebate-claims { session-id: session-id }))
)

;; Calculate potential rebate for given parameters
(define-read-only (calculate-rebate 
  (energy-consumed uint)
  (congestion-cost uint))
  (let
    (
      (excess-congestion (if (> congestion-cost congestion-threshold)
                           (- congestion-cost congestion-threshold)
                           u0))
      (rebate-amount (/ (* excess-congestion rebate-rate-percentage) u100))
    )
    (ok {
      baseline-cost: (* energy-consumed baseline-tariff-rate),
      excess-congestion: excess-congestion,
      rebate-amount: rebate-amount
    })
  )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  (ok {
    total-sessions: (var-get total-sessions),
    total-rebates-paid: (var-get total-rebates-paid),
    contract-balance: (var-get contract-balance),
    paused: (var-get paused)
  })
)

;; Get baseline tariff rate
(define-read-only (get-baseline-tariff)
  (ok baseline-tariff-rate)
)

;; Get congestion threshold
(define-read-only (get-congestion-threshold)
  (ok congestion-threshold)
)

;; Get rebate rate percentage
(define-read-only (get-rebate-rate)
  (ok rebate-rate-percentage)
)

;; Get authorized operators
(define-read-only (get-authorized-operators)
  (ok (var-get authorized-operators))
)

;; title: rebate-settlement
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

