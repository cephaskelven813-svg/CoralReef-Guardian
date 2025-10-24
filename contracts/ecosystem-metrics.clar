;; ecosystem-metrics.clar
;; Quantify coral growth rates, fish biomass, wave attenuation, and tourism value

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-invalid-data (err u302))
(define-constant err-unauthorized (err u303))

;; Metric types
(define-constant metric-growth-rate u1)
(define-constant metric-fish-biomass u2)
(define-constant metric-wave-attenuation u3)
(define-constant metric-tourism-value u4)

;; Data Variables
(define-data-var metric-counter uint u0)
(define-data-var total-metrics-recorded uint u0)

;; Data Maps
(define-map coral-growth-metrics
  { reef-id: uint, measurement-index: uint }
  {
    growth-rate: uint,
    measurement-period: uint,
    coral-species: (string-ascii 50),
    recorder: principal,
    timestamp: uint
  }
)

(define-map fish-biomass-metrics
  { reef-id: uint, measurement-index: uint }
  {
    biomass: uint,
    species-diversity: uint,
    dominant-species: (string-ascii 50),
    recorder: principal,
    timestamp: uint
  }
)

(define-map wave-attenuation-metrics
  { reef-id: uint, measurement-index: uint }
  {
    attenuation-percentage: uint,
    wave-height-reduction: uint,
    coastal-protection-score: uint,
    recorder: principal,
    timestamp: uint
  }
)

(define-map tourism-value-metrics
  { reef-id: uint, measurement-index: uint }
  {
    annual-visitors: uint,
    economic-value: uint,
    visitor-satisfaction: uint,
    recorder: principal,
    timestamp: uint
  }
)

(define-map comprehensive-metrics
  { metric-id: uint }
  {
    reef-id: uint,
    metric-type: uint,
    metric-value: uint,
    calculated-score: uint,
    metadata: (string-ascii 200),
    recorder: principal,
    timestamp: uint
  }
)

(define-map reef-performance
  { reef-id: uint }
  {
    overall-score: uint,
    growth-score: uint,
    biomass-score: uint,
    protection-score: uint,
    economic-score: uint,
    last-updated: uint
  }
)

(define-map authorized-analysts
  { analyst: principal }
  { authorized: bool, metrics-recorded: uint }
)

(define-map metric-trends
  { reef-id: uint, metric-type: uint }
  {
    trend-direction: int,
    change-percentage: uint,
    measurement-count: uint
  }
)

;; Authorization Functions
(define-public (authorize-analyst (analyst principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-analysts
      { analyst: analyst }
      { authorized: true, metrics-recorded: u0 }
    ))
  )
)

(define-public (revoke-analyst (analyst principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-analysts
      { analyst: analyst }
      { authorized: false, metrics-recorded: u0 }
    ))
  )
)

(define-read-only (is-authorized-analyst (analyst principal))
  (default-to false
    (get authorized (map-get? authorized-analysts { analyst: analyst }))
  )
)

;; Metric Recording Functions
(define-public (record-growth-rate
  (reef-id uint)
  (measurement-index uint)
  (growth-rate uint)
  (measurement-period uint)
  (coral-species (string-ascii 50))
)
  (begin
    (asserts! (is-authorized-analyst tx-sender) err-unauthorized)
    (asserts! (<= growth-rate u1000) err-invalid-data)
    
    (map-set coral-growth-metrics
      { reef-id: reef-id, measurement-index: measurement-index }
      {
        growth-rate: growth-rate,
        measurement-period: measurement-period,
        coral-species: coral-species,
        recorder: tx-sender,
        timestamp: stacks-block-height
      }
    )
    (var-set total-metrics-recorded (+ (var-get total-metrics-recorded) u1))
    (ok true)
  )
)

(define-public (record-fish-biomass
  (reef-id uint)
  (measurement-index uint)
  (biomass uint)
  (species-diversity uint)
  (dominant-species (string-ascii 50))
)
  (begin
    (asserts! (is-authorized-analyst tx-sender) err-unauthorized)
    (asserts! (<= species-diversity u500) err-invalid-data)
    
    (map-set fish-biomass-metrics
      { reef-id: reef-id, measurement-index: measurement-index }
      {
        biomass: biomass,
        species-diversity: species-diversity,
        dominant-species: dominant-species,
        recorder: tx-sender,
        timestamp: stacks-block-height
      }
    )
    (var-set total-metrics-recorded (+ (var-get total-metrics-recorded) u1))
    (ok true)
  )
)

(define-public (record-wave-attenuation
  (reef-id uint)
  (measurement-index uint)
  (attenuation-percentage uint)
  (wave-height-reduction uint)
  (coastal-protection-score uint)
)
  (begin
    (asserts! (is-authorized-analyst tx-sender) err-unauthorized)
    (asserts! (<= attenuation-percentage u100) err-invalid-data)
    (asserts! (<= coastal-protection-score u100) err-invalid-data)
    
    (map-set wave-attenuation-metrics
      { reef-id: reef-id, measurement-index: measurement-index }
      {
        attenuation-percentage: attenuation-percentage,
        wave-height-reduction: wave-height-reduction,
        coastal-protection-score: coastal-protection-score,
        recorder: tx-sender,
        timestamp: stacks-block-height
      }
    )
    (var-set total-metrics-recorded (+ (var-get total-metrics-recorded) u1))
    (ok true)
  )
)

(define-public (record-tourism-value
  (reef-id uint)
  (measurement-index uint)
  (annual-visitors uint)
  (economic-value uint)
  (visitor-satisfaction uint)
)
  (begin
    (asserts! (is-authorized-analyst tx-sender) err-unauthorized)
    (asserts! (<= visitor-satisfaction u100) err-invalid-data)
    
    (map-set tourism-value-metrics
      { reef-id: reef-id, measurement-index: measurement-index }
      {
        annual-visitors: annual-visitors,
        economic-value: economic-value,
        visitor-satisfaction: visitor-satisfaction,
        recorder: tx-sender,
        timestamp: stacks-block-height
      }
    )
    (var-set total-metrics-recorded (+ (var-get total-metrics-recorded) u1))
    (ok true)
  )
)

(define-public (record-comprehensive-metric
  (reef-id uint)
  (metric-type uint)
  (metric-value uint)
  (metadata (string-ascii 200))
)
  (let
    (
      (metric-id (+ (var-get metric-counter) u1))
      (calculated-score (calculate-metric-score metric-type metric-value))
      (analyst-info (unwrap! (map-get? authorized-analysts { analyst: tx-sender }) err-unauthorized))
    )
    (asserts! (get authorized analyst-info) err-unauthorized)
    (asserts! (>= metric-type u1) err-invalid-data)
    (asserts! (<= metric-type u4) err-invalid-data)
    
    (map-set comprehensive-metrics
      { metric-id: metric-id }
      {
        reef-id: reef-id,
        metric-type: metric-type,
        metric-value: metric-value,
        calculated-score: calculated-score,
        metadata: metadata,
        recorder: tx-sender,
        timestamp: stacks-block-height
      }
    )
    
    (map-set authorized-analysts
      { analyst: tx-sender }
      (merge analyst-info {
        metrics-recorded: (+ (get metrics-recorded analyst-info) u1)
      })
    )
    
    (var-set metric-counter metric-id)
    (var-set total-metrics-recorded (+ (var-get total-metrics-recorded) u1))
    (ok metric-id)
  )
)

(define-public (update-reef-performance
  (reef-id uint)
  (growth-score uint)
  (biomass-score uint)
  (protection-score uint)
  (economic-score uint)
)
  (let
    (
      (overall-score (/ (+ (+ (+ growth-score biomass-score) protection-score) economic-score) u4))
    )
    (asserts! (is-authorized-analyst tx-sender) err-unauthorized)
    (asserts! (<= growth-score u100) err-invalid-data)
    (asserts! (<= biomass-score u100) err-invalid-data)
    (asserts! (<= protection-score u100) err-invalid-data)
    (asserts! (<= economic-score u100) err-invalid-data)
    
    (map-set reef-performance
      { reef-id: reef-id }
      {
        overall-score: overall-score,
        growth-score: growth-score,
        biomass-score: biomass-score,
        protection-score: protection-score,
        economic-score: economic-score,
        last-updated: stacks-block-height
      }
    )
    (ok overall-score)
  )
)

;; Read-only Functions
(define-read-only (get-growth-metric (reef-id uint) (measurement-index uint))
  (map-get? coral-growth-metrics { reef-id: reef-id, measurement-index: measurement-index })
)

(define-read-only (get-biomass-metric (reef-id uint) (measurement-index uint))
  (map-get? fish-biomass-metrics { reef-id: reef-id, measurement-index: measurement-index })
)

(define-read-only (get-wave-metric (reef-id uint) (measurement-index uint))
  (map-get? wave-attenuation-metrics { reef-id: reef-id, measurement-index: measurement-index })
)

(define-read-only (get-tourism-metric (reef-id uint) (measurement-index uint))
  (map-get? tourism-value-metrics { reef-id: reef-id, measurement-index: measurement-index })
)

(define-read-only (get-comprehensive-metric (metric-id uint))
  (map-get? comprehensive-metrics { metric-id: metric-id })
)

(define-read-only (get-reef-performance (reef-id uint))
  (map-get? reef-performance { reef-id: reef-id })
)

(define-read-only (get-total-metrics)
  (ok (var-get total-metrics-recorded))
)

(define-read-only (get-analyst-info (analyst principal))
  (map-get? authorized-analysts { analyst: analyst })
)

;; Private helper function
(define-private (calculate-metric-score (metric-type uint) (metric-value uint))
  (if (is-eq metric-type metric-growth-rate)
    (if (>= metric-value u50) u100 (* metric-value u2))
    (if (is-eq metric-type metric-fish-biomass)
      (if (>= metric-value u1000) u100 (/ metric-value u10))
      (if (is-eq metric-type metric-wave-attenuation)
        metric-value
        (if (>= metric-value u10000) u100 (/ metric-value u100))
      )
    )
  )
)

;; Initialize contract owner as authorized analyst
(map-set authorized-analysts
  { analyst: contract-owner }
  { authorized: true, metrics-recorded: u0 }
)

;; title: ecosystem-metrics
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

