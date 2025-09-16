;; Tollbit Toll Payment Contract
;; Handles journey initiation, toll payments, and verification

;; Constants
(define-constant contract-owner tx-sender)
(define-constant toll-manager-contract .toll-manager)
(define-constant err-unauthorized (err u200))
(define-constant err-journey-exists (err u201))
(define-constant err-journey-not-found (err u202))
(define-constant err-checkpoint-not-found (err u203))
(define-constant err-checkpoint-inactive (err u204))
(define-constant err-insufficient-payment (err u205))
(define-constant err-invalid-checkpoint (err u206))
(define-constant err-journey-already-ended (err u207))
(define-constant err-same-checkpoint (err u208))
(define-constant err-system-paused (err u209))
(define-constant err-invalid-journey-state (err u210))
(define-constant err-payment-failed (err u211))

;; Data Variables
(define-data-var next-journey-id uint u1)
(define-data-var total-journeys uint u0)
(define-data-var total-payments uint u0)
(define-data-var base-multiplier uint u100) ;; Base price multiplier (100 = 1.0x)
(define-data-var distance-multiplier uint u10) ;; Distance price multiplier

;; Data Maps
(define-map journeys
  uint ;; journey-id
  {
    user: principal,
    start-checkpoint: uint,
    current-checkpoint: uint,
    end-checkpoint: (optional uint),
    total-distance: uint,
    total-cost: uint,
    started-at: uint,
    ended-at: (optional uint),
    active: bool,
    payments-count: uint
  }
)

(define-map user-active-journey
  principal ;; user
  uint ;; journey-id
)

(define-map journey-payments
  { journey-id: uint, payment-index: uint }
  {
    checkpoint-id: uint,
    amount: uint,
    timestamp: uint,
    verified: bool
  }
)

(define-map checkpoint-passages
  { user: principal, checkpoint-id: uint }
  {
    last-passage: uint,
    total-passages: uint
  }
)

;; Journey Management Functions
(define-public (start-journey (start-checkpoint-id uint))
  (let
    (
      (journey-id (var-get next-journey-id))
      (checkpoint-info (unwrap! (contract-call? toll-manager-contract get-checkpoint-info start-checkpoint-id) err-checkpoint-not-found))
      (existing-journey (map-get? user-active-journey tx-sender))
    )
    ;; Validation checks
    (asserts! (is-none existing-journey) err-journey-exists)
    (asserts! (not (contract-call? toll-manager-contract is-system-paused)) err-system-paused)
    (asserts! (get active checkpoint-info) err-checkpoint-inactive)
    
    ;; Create new journey
    (map-set journeys journey-id
      {
        user: tx-sender,
        start-checkpoint: start-checkpoint-id,
        current-checkpoint: start-checkpoint-id,
        end-checkpoint: none,
        total-distance: u0,
        total-cost: u0,
        started-at: burn-block-height,
        ended-at: none,
        active: true,
        payments-count: u0
      }
    )
    
    ;; Track user's active journey
    (map-set user-active-journey tx-sender journey-id)
    
    ;; Update journey counter
    (var-set next-journey-id (+ journey-id u1))
    (var-set total-journeys (+ (var-get total-journeys) u1))
    
    ;; Record passage at start checkpoint
    (update-checkpoint-passage tx-sender start-checkpoint-id)
    
    (ok journey-id)
  )
)

(define-public (pay-toll (checkpoint-id uint))
  (let
    (
      (journey-id (unwrap! (map-get? user-active-journey tx-sender) err-journey-not-found))
      (journey-data (unwrap! (map-get? journeys journey-id) err-journey-not-found))
      (checkpoint-info (unwrap! (contract-call? toll-manager-contract get-checkpoint-info checkpoint-id) err-checkpoint-not-found))
      (checkpoint-price (get base-price checkpoint-info))
      (current-checkpoint (get current-checkpoint journey-data))
      (distance (unwrap! (contract-call? toll-manager-contract calculate-distance current-checkpoint checkpoint-id) err-invalid-checkpoint))
      (calculated-toll (calculate-toll-amount checkpoint-price distance))
      (payment-index (get payments-count journey-data))
    )
    ;; Validation checks
    (asserts! (get active journey-data) err-invalid-journey-state)
    (asserts! (get active checkpoint-info) err-checkpoint-inactive)
    (asserts! (not (is-eq current-checkpoint checkpoint-id)) err-same-checkpoint)
    (asserts! (not (contract-call? toll-manager-contract is-system-paused)) err-system-paused)
    
    ;; Process payment
    (try! (stx-transfer? calculated-toll tx-sender (as-contract tx-sender)))
    
    ;; Record payment
    (map-set journey-payments { journey-id: journey-id, payment-index: payment-index }
      {
        checkpoint-id: checkpoint-id,
        amount: calculated-toll,
        timestamp: burn-block-height,
        verified: true
      }
    )
    
    ;; Update journey data
    (map-set journeys journey-id
      (merge journey-data 
        {
          current-checkpoint: checkpoint-id,
          total-distance: (+ (get total-distance journey-data) distance),
          total-cost: (+ (get total-cost journey-data) calculated-toll),
          payments-count: (+ payment-index u1)
        }
      )
    )
    
    ;; Update checkpoint passage tracking
    (update-checkpoint-passage tx-sender checkpoint-id)
    
    ;; Update system stats
    (var-set total-payments (+ (var-get total-payments) u1))
    
    ;; Notify toll manager of passage (for revenue tracking)
    (try! (contract-call? toll-manager-contract update-checkpoint-stats checkpoint-id calculated-toll))
    
    (ok calculated-toll)
  )
)

(define-public (end-journey (end-checkpoint-id uint))
  (let
    (
      (journey-id (unwrap! (map-get? user-active-journey tx-sender) err-journey-not-found))
      (journey-data (unwrap! (map-get? journeys journey-id) err-journey-not-found))
      (checkpoint-info (unwrap! (contract-call? toll-manager-contract get-checkpoint-info end-checkpoint-id) err-checkpoint-not-found))
    )
    ;; Validation checks
    (asserts! (get active journey-data) err-journey-already-ended)
    (asserts! (get active checkpoint-info) err-checkpoint-inactive)
    
    ;; If ending at different checkpoint, process final payment
    (let ((final-payment
      (if (not (is-eq (get current-checkpoint journey-data) end-checkpoint-id))
        (unwrap! (pay-toll end-checkpoint-id) err-payment-failed)
        u0
      )))
      
      ;; Update journey as ended
      (let ((updated-journey (unwrap! (map-get? journeys journey-id) err-journey-not-found)))
        (map-set journeys journey-id
          (merge updated-journey 
            {
              end-checkpoint: (some end-checkpoint-id),
              ended-at: (some burn-block-height),
              active: false
            }
          )
        )
      )
      
      ;; Remove active journey tracking
      (map-delete user-active-journey tx-sender)
      
      (ok journey-id)
    )
  )
)

;; Helper Functions
(define-private (calculate-toll-amount (base-price uint) (distance uint))
  (let
    (
      (base-cost (/ (* base-price (var-get base-multiplier)) u100))
      (distance-cost (/ (* distance (var-get distance-multiplier)) u1000))
    )
    (+ base-cost distance-cost)
  )
)

(define-private (update-checkpoint-passage (user principal) (checkpoint-id uint))
  (let
    (
      (passage-key { user: user, checkpoint-id: checkpoint-id })
      (existing-passage (map-get? checkpoint-passages passage-key))
    )
    (match existing-passage
      passage-data
      (map-set checkpoint-passages passage-key
        {
          last-passage: burn-block-height,
          total-passages: (+ (get total-passages passage-data) u1)
        }
      )
      (map-set checkpoint-passages passage-key
        {
          last-passage: burn-block-height,
          total-passages: u1
        }
      )
    )
  )
)

;; Admin Functions
(define-public (update-base-multiplier (new-multiplier uint))
  (begin
    (asserts! (contract-call? toll-manager-contract is-admin tx-sender) err-unauthorized)
    (asserts! (> new-multiplier u0) err-insufficient-payment)
    (var-set base-multiplier new-multiplier)
    (ok true)
  )
)

(define-public (update-distance-multiplier (new-multiplier uint))
  (begin
    (asserts! (contract-call? toll-manager-contract is-admin tx-sender) err-unauthorized)
    (asserts! (> new-multiplier u0) err-insufficient-payment)
    (var-set distance-multiplier new-multiplier)
    (ok true)
  )
)

(define-public (emergency-end-journey (user principal))
  (let
    (
      (journey-id (unwrap! (map-get? user-active-journey user) err-journey-not-found))
      (journey-data (unwrap! (map-get? journeys journey-id) err-journey-not-found))
    )
    (asserts! (contract-call? toll-manager-contract is-admin tx-sender) err-unauthorized)
    
    ;; Force end the journey
    (map-set journeys journey-id
      (merge journey-data 
        {
          end-checkpoint: (some (get current-checkpoint journey-data)),
          ended-at: (some burn-block-height),
          active: false
        }
      )
    )
    
    ;; Remove active journey tracking
    (map-delete user-active-journey user)
    
    (ok journey-id)
  )
)

;; Read-only Functions
(define-read-only (get-journey-info (journey-id uint))
  (map-get? journeys journey-id)
)

(define-read-only (get-user-active-journey (user principal))
  (match (map-get? user-active-journey user)
    journey-id (map-get? journeys journey-id)
    none
  )
)

(define-read-only (get-journey-payment (journey-id uint) (payment-index uint))
  (map-get? journey-payments { journey-id: journey-id, payment-index: payment-index })
)

(define-read-only (get-checkpoint-passage-stats (user principal) (checkpoint-id uint))
  (map-get? checkpoint-passages { user: user, checkpoint-id: checkpoint-id })
)


(define-read-only (get-system-stats)
  {
    total-journeys: (var-get total-journeys),
    total-payments: (var-get total-payments),
    next-journey-id: (var-get next-journey-id),
    base-multiplier: (var-get base-multiplier),
    distance-multiplier: (var-get distance-multiplier)
  }
)

(define-read-only (get-pricing-config)
  {
    base-multiplier: (var-get base-multiplier),
    distance-multiplier: (var-get distance-multiplier)
  }
)

