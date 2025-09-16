;; Tollbit Toll Manager Contract
;; Manages toll checkpoints, pricing, and administrative functions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-checkpoint-exists (err u101))
(define-constant err-checkpoint-not-found (err u102))
(define-constant err-invalid-price (err u103))
(define-constant err-invalid-coordinates (err u104))
(define-constant err-checkpoint-inactive (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-invalid-name (err u107))

;; Data Variables
(define-data-var next-checkpoint-id uint u1)
(define-data-var total-revenue uint u0)
(define-data-var system-paused bool false)
(define-data-var max-checkpoint-name-length uint u50)

;; Data Maps
(define-map checkpoints
  uint ;; checkpoint-id
  {
    name: (string-ascii 50),
    latitude: int,
    longitude: int,
    base-price: uint,
    active: bool,
    created-at: uint,
    total-passages: uint,
    total-revenue: uint
  }
)

(define-map checkpoint-names
  (string-ascii 50) ;; name
  uint ;; checkpoint-id
)

(define-map owner-permissions
  principal
  bool
)

;; Admin Functions
(define-public (add-admin (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set owner-permissions admin true)
    (ok true)
  )
)

(define-public (remove-admin (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete owner-permissions admin)
    (ok true)
  )
)

(define-read-only (is-admin (user principal))
  (or 
    (is-eq user contract-owner)
    (default-to false (map-get? owner-permissions user))
  )
)

;; System Control Functions
(define-public (pause-system)
  (begin
    (asserts! (is-admin tx-sender) err-owner-only)
    (var-set system-paused true)
    (ok true)
  )
)

(define-public (unpause-system)
  (begin
    (asserts! (is-admin tx-sender) err-owner-only)
    (var-set system-paused false)
    (ok true)
  )
)

(define-read-only (is-system-paused)
  (var-get system-paused)
)

;; Checkpoint Management Functions
(define-public (register-checkpoint 
  (name (string-ascii 50))
  (latitude int)
  (longitude int)
  (base-price uint)
)
  (let
    (
      (checkpoint-id (var-get next-checkpoint-id))
      (name-length (len name))
    )
    (asserts! (is-admin tx-sender) err-owner-only)
    (asserts! (not (var-get system-paused)) err-checkpoint-inactive)
    (asserts! (> name-length u0) err-invalid-name)
    (asserts! (<= name-length (var-get max-checkpoint-name-length)) err-invalid-name)
    (asserts! (is-none (map-get? checkpoint-names name)) err-checkpoint-exists)
    (asserts! (> base-price u0) err-invalid-price)
    (asserts! (and (>= latitude -90000000) (<= latitude 90000000)) err-invalid-coordinates)
    (asserts! (and (>= longitude -180000000) (<= longitude 180000000)) err-invalid-coordinates)
    
    (map-set checkpoints checkpoint-id
      {
        name: name,
        latitude: latitude,
        longitude: longitude,
        base-price: base-price,
        active: true,
        created-at: burn-block-height,
        total-passages: u0,
        total-revenue: u0
      }
    )
    
    (map-set checkpoint-names name checkpoint-id)
    (var-set next-checkpoint-id (+ checkpoint-id u1))
    
    (ok checkpoint-id)
  )
)

(define-public (update-checkpoint-price (checkpoint-id uint) (new-price uint))
  (let
    (
      (checkpoint-data (unwrap! (map-get? checkpoints checkpoint-id) err-checkpoint-not-found))
    )
    (asserts! (is-admin tx-sender) err-owner-only)
    (asserts! (> new-price u0) err-invalid-price)
    
    (map-set checkpoints checkpoint-id
      (merge checkpoint-data { base-price: new-price })
    )
    
    (ok true)
  )
)

(define-public (toggle-checkpoint-status (checkpoint-id uint))
  (let
    (
      (checkpoint-data (unwrap! (map-get? checkpoints checkpoint-id) err-checkpoint-not-found))
      (current-status (get active checkpoint-data))
    )
    (asserts! (is-admin tx-sender) err-owner-only)
    
    (map-set checkpoints checkpoint-id
      (merge checkpoint-data { active: (not current-status) })
    )
    
    (ok (not current-status))
  )
)

(define-public (update-checkpoint-stats (checkpoint-id uint) (passage-fee uint))
  (let
    (
      (checkpoint-data (unwrap! (map-get? checkpoints checkpoint-id) err-checkpoint-not-found))
      (current-passages (get total-passages checkpoint-data))
      (current-revenue (get total-revenue checkpoint-data))
    )
    ;; Only allow the toll-payment contract to call this
    (asserts! (is-eq contract-caller (as-contract tx-sender)) err-owner-only)
    
    (map-set checkpoints checkpoint-id
      (merge checkpoint-data 
        {
          total-passages: (+ current-passages u1),
          total-revenue: (+ current-revenue passage-fee)
        }
      )
    )
    
    (var-set total-revenue (+ (var-get total-revenue) passage-fee))
    
    (ok true)
  )
)

;; Revenue Management
(define-public (collect-revenue (amount uint))
  (let
    (
      (available-revenue (var-get total-revenue))
    )
    (asserts! (is-admin tx-sender) err-owner-only)
    (asserts! (<= amount available-revenue) err-insufficient-funds)
    
    (var-set total-revenue (- available-revenue amount))
    
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    
    (ok amount)
  )
)

(define-public (collect-all-revenue)
  (let
    (
      (available-revenue (var-get total-revenue))
    )
    (asserts! (is-admin tx-sender) err-owner-only)
    (asserts! (> available-revenue u0) err-insufficient-funds)
    
    (var-set total-revenue u0)
    
    (try! (as-contract (stx-transfer? available-revenue tx-sender contract-owner)))
    
    (ok available-revenue)
  )
)

;; Read-only Functions
(define-read-only (get-checkpoint-info (checkpoint-id uint))
  (map-get? checkpoints checkpoint-id)
)

(define-read-only (get-checkpoint-by-name (name (string-ascii 50)))
  (match (map-get? checkpoint-names name)
    checkpoint-id (map-get? checkpoints checkpoint-id)
    none
  )
)

(define-read-only (get-checkpoint-price (checkpoint-id uint))
  (match (map-get? checkpoints checkpoint-id)
    checkpoint-data (some (get base-price checkpoint-data))
    none
  )
)

(define-read-only (is-checkpoint-active (checkpoint-id uint))
  (match (map-get? checkpoints checkpoint-id)
    checkpoint-data (get active checkpoint-data)
    false
  )
)

(define-read-only (get-total-checkpoints)
  (- (var-get next-checkpoint-id) u1)
)

(define-read-only (get-system-revenue)
  (var-get total-revenue)
)

(define-read-only (get-checkpoint-stats (checkpoint-id uint))
  (match (map-get? checkpoints checkpoint-id)
    checkpoint-data 
    (some {
      passages: (get total-passages checkpoint-data),
      revenue: (get total-revenue checkpoint-data)
    })
    none
  )
)

(define-read-only (get-system-stats)
  {
    total-checkpoints: (get-total-checkpoints),
    total-revenue: (var-get total-revenue),
    system-paused: (var-get system-paused),
    contract-owner: contract-owner
  }
)

;; Distance calculation helper (simplified Manhattan distance)
(define-read-only (calculate-distance (checkpoint1-id uint) (checkpoint2-id uint))
  (let
    (
      (checkpoint1 (unwrap! (map-get? checkpoints checkpoint1-id) (err u0)))
      (checkpoint2 (unwrap! (map-get? checkpoints checkpoint2-id) (err u0)))
      (lat-diff (if (> (get latitude checkpoint1) (get latitude checkpoint2))
                   (- (get latitude checkpoint1) (get latitude checkpoint2))
                   (- (get latitude checkpoint2) (get latitude checkpoint1))))
      (lon-diff (if (> (get longitude checkpoint1) (get longitude checkpoint2))
                   (- (get longitude checkpoint1) (get longitude checkpoint2))
                   (- (get longitude checkpoint2) (get longitude checkpoint1))))
    )
    (ok (to-uint (+ lat-diff lon-diff)))
  )
)


