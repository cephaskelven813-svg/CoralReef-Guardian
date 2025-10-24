;; reef-registry.clar
;; Document coral coverage, species composition, bleaching extent, and structural complexity

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-data (err u103))
(define-constant err-unauthorized (err u104))

;; Data Variables
(define-data-var reef-counter uint u0)
(define-data-var total-registered-reefs uint u0)

;; Data Maps
(define-map reef-records
  { reef-id: uint }
  {
    recorder: principal,
    location: (string-ascii 100),
    coral-coverage: uint,
    species-count: uint,
    bleaching-extent: uint,
    structural-complexity: uint,
    recorded-at: uint,
    status: (string-ascii 20)
  }
)

(define-map reef-history
  { reef-id: uint, record-index: uint }
  {
    coral-coverage: uint,
    bleaching-extent: uint,
    timestamp: uint
  }
)

(define-map authorized-recorders
  { recorder: principal }
  { authorized: bool }
)

(define-map recorder-stats
  { recorder: principal }
  {
    total-records: uint,
    last-recorded: uint
  }
)

(define-map reef-metadata
  { reef-id: uint }
  {
    depth: uint,
    area: uint,
    protection-status: (string-ascii 50)
  }
)

;; Authorization Functions
(define-public (authorize-recorder (recorder principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-recorders { recorder: recorder } { authorized: true }))
  )
)

(define-public (revoke-recorder (recorder principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-recorders { recorder: recorder } { authorized: false }))
  )
)

(define-read-only (is-authorized (recorder principal))
  (default-to false (get authorized (map-get? authorized-recorders { recorder: recorder })))
)

;; Core Reef Registry Functions
(define-public (register-reef 
  (location (string-ascii 100))
  (coral-coverage uint)
  (species-count uint)
  (bleaching-extent uint)
  (structural-complexity uint)
  (depth uint)
  (area uint)
  (protection-status (string-ascii 50))
)
  (let
    (
      (reef-id (+ (var-get reef-counter) u1))
      (current-stats (default-to 
        { total-records: u0, last-recorded: u0 }
        (map-get? recorder-stats { recorder: tx-sender })
      ))
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (<= coral-coverage u100) err-invalid-data)
    (asserts! (<= bleaching-extent u100) err-invalid-data)
    (asserts! (<= structural-complexity u10) err-invalid-data)
    
    (map-set reef-records
      { reef-id: reef-id }
      {
        recorder: tx-sender,
        location: location,
        coral-coverage: coral-coverage,
        species-count: species-count,
        bleaching-extent: bleaching-extent,
        structural-complexity: structural-complexity,
        recorded-at: stacks-block-height,
        status: "active"
      }
    )
    
    (map-set reef-metadata
      { reef-id: reef-id }
      {
        depth: depth,
        area: area,
        protection-status: protection-status
      }
    )
    
    (map-set reef-history
      { reef-id: reef-id, record-index: u0 }
      {
        coral-coverage: coral-coverage,
        bleaching-extent: bleaching-extent,
        timestamp: stacks-block-height
      }
    )
    
    (map-set recorder-stats
      { recorder: tx-sender }
      {
        total-records: (+ (get total-records current-stats) u1),
        last-recorded: stacks-block-height
      }
    )
    
    (var-set reef-counter reef-id)
    (var-set total-registered-reefs (+ (var-get total-registered-reefs) u1))
    (ok reef-id)
  )
)

(define-public (update-reef-status
  (reef-id uint)
  (coral-coverage uint)
  (species-count uint)
  (bleaching-extent uint)
  (structural-complexity uint)
)
  (let
    (
      (reef (unwrap! (map-get? reef-records { reef-id: reef-id }) err-not-found))
      (current-stats (default-to
        { total-records: u0, last-recorded: u0 }
        (map-get? recorder-stats { recorder: tx-sender })
      ))
      (history-count (get total-records current-stats))
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (<= coral-coverage u100) err-invalid-data)
    (asserts! (<= bleaching-extent u100) err-invalid-data)
    (asserts! (<= structural-complexity u10) err-invalid-data)
    
    (map-set reef-records
      { reef-id: reef-id }
      (merge reef {
        coral-coverage: coral-coverage,
        species-count: species-count,
        bleaching-extent: bleaching-extent,
        structural-complexity: structural-complexity,
        recorded-at: stacks-block-height
      })
    )
    
    (map-set reef-history
      { reef-id: reef-id, record-index: history-count }
      {
        coral-coverage: coral-coverage,
        bleaching-extent: bleaching-extent,
        timestamp: stacks-block-height
      }
    )
    
    (ok true)
  )
)

(define-public (mark-reef-status (reef-id uint) (status (string-ascii 20)))
  (let
    (
      (reef (unwrap! (map-get? reef-records { reef-id: reef-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get recorder reef)) err-unauthorized)
    (map-set reef-records
      { reef-id: reef-id }
      (merge reef { status: status })
    )
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-reef-record (reef-id uint))
  (map-get? reef-records { reef-id: reef-id })
)

(define-read-only (get-reef-metadata (reef-id uint))
  (map-get? reef-metadata { reef-id: reef-id })
)

(define-read-only (get-reef-history (reef-id uint) (record-index uint))
  (map-get? reef-history { reef-id: reef-id, record-index: record-index })
)

(define-read-only (get-recorder-stats (recorder principal))
  (map-get? recorder-stats { recorder: recorder })
)

(define-read-only (get-total-reefs)
  (ok (var-get total-registered-reefs))
)

(define-read-only (get-reef-counter)
  (ok (var-get reef-counter))
)

(define-read-only (calculate-health-score (reef-id uint))
  (let
    (
      (reef (unwrap! (map-get? reef-records { reef-id: reef-id }) err-not-found))
      (coverage (get coral-coverage reef))
      (bleaching (get bleaching-extent reef))
      (complexity (get structural-complexity reef))
      (health-score (+ (+ coverage (* complexity u10)) (- u100 bleaching)))
    )
    (ok health-score)
  )
)

;; Initialize contract owner as authorized recorder
(map-set authorized-recorders { recorder: contract-owner } { authorized: true })

;; title: reef-registry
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

