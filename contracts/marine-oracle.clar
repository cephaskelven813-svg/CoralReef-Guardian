;; marine-oracle.clar
;; Underwater cameras, temperature loggers, pH sensors, and diver survey data

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-data (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-already-submitted (err u204))

;; Data source types
(define-constant source-camera u1)
(define-constant source-temperature u2)
(define-constant source-ph-sensor u3)
(define-constant source-diver-survey u4)

;; Data Variables
(define-data-var data-submission-counter uint u0)
(define-data-var total-data-points uint u0)
(define-data-var validation-threshold uint u3)

;; Data Maps
(define-map data-submissions
  { submission-id: uint }
  {
    submitter: principal,
    data-source: uint,
    reef-id: uint,
    data-value: uint,
    metadata: (string-ascii 200),
    timestamp: uint,
    validated: bool,
    validation-count: uint
  }
)

(define-map temperature-readings
  { reef-id: uint, reading-index: uint }
  {
    temperature: uint,
    recorder: principal,
    timestamp: uint,
    validated: bool
  }
)

(define-map ph-readings
  { reef-id: uint, reading-index: uint }
  {
    ph-value: uint,
    recorder: principal,
    timestamp: uint,
    validated: bool
  }
)

(define-map diver-surveys
  { survey-id: uint }
  {
    diver: principal,
    reef-id: uint,
    visibility: uint,
    water-quality: uint,
    fish-abundance: uint,
    notes: (string-ascii 500),
    timestamp: uint
  }
)

(define-map authorized-data-sources
  { source: principal }
  { authorized: bool, source-type: uint }
)

(define-map data-validators
  { validator: principal }
  { authorized: bool, validations-count: uint }
)

(define-map validation-records
  { submission-id: uint, validator: principal }
  { validated: bool, timestamp: uint }
)

(define-map source-statistics
  { source: principal }
  {
    total-submissions: uint,
    validated-submissions: uint,
    last-submission: uint
  }
)

;; Authorization Functions
(define-public (authorize-data-source (source principal) (source-type uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= source-type u4) err-invalid-data)
    (asserts! (>= source-type u1) err-invalid-data)
    (ok (map-set authorized-data-sources 
      { source: source } 
      { authorized: true, source-type: source-type }
    ))
  )
)

(define-public (authorize-validator (validator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set data-validators 
      { validator: validator } 
      { authorized: true, validations-count: u0 }
    ))
  )
)

(define-public (revoke-data-source (source principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-data-sources { source: source }))
  )
)

(define-read-only (is-authorized-source (source principal))
  (default-to false 
    (get authorized (map-get? authorized-data-sources { source: source }))
  )
)

(define-read-only (is-authorized-validator (validator principal))
  (default-to false
    (get authorized (map-get? data-validators { validator: validator }))
  )
)

;; Data Submission Functions
(define-public (submit-data
  (data-source uint)
  (reef-id uint)
  (data-value uint)
  (metadata (string-ascii 200))
)
  (let
    (
      (submission-id (+ (var-get data-submission-counter) u1))
      (current-stats (default-to
        { total-submissions: u0, validated-submissions: u0, last-submission: u0 }
        (map-get? source-statistics { source: tx-sender })
      ))
    )
    (asserts! (is-authorized-source tx-sender) err-unauthorized)
    (asserts! (>= data-source u1) err-invalid-data)
    (asserts! (<= data-source u4) err-invalid-data)
    
    (map-set data-submissions
      { submission-id: submission-id }
      {
        submitter: tx-sender,
        data-source: data-source,
        reef-id: reef-id,
        data-value: data-value,
        metadata: metadata,
        timestamp: stacks-block-height,
        validated: false,
        validation-count: u0
      }
    )
    
    (map-set source-statistics
      { source: tx-sender }
      {
        total-submissions: (+ (get total-submissions current-stats) u1),
        validated-submissions: (get validated-submissions current-stats),
        last-submission: stacks-block-height
      }
    )
    
    (var-set data-submission-counter submission-id)
    (var-set total-data-points (+ (var-get total-data-points) u1))
    (ok submission-id)
  )
)

(define-public (submit-temperature
  (reef-id uint)
  (temperature uint)
  (reading-index uint)
)
  (begin
    (asserts! (is-authorized-source tx-sender) err-unauthorized)
    (asserts! (>= temperature u0) err-invalid-data)
    (asserts! (<= temperature u50) err-invalid-data)
    
    (map-set temperature-readings
      { reef-id: reef-id, reading-index: reading-index }
      {
        temperature: temperature,
        recorder: tx-sender,
        timestamp: stacks-block-height,
        validated: false
      }
    )
    (ok true)
  )
)

(define-public (submit-ph-reading
  (reef-id uint)
  (ph-value uint)
  (reading-index uint)
)
  (begin
    (asserts! (is-authorized-source tx-sender) err-unauthorized)
    (asserts! (>= ph-value u0) err-invalid-data)
    (asserts! (<= ph-value u140) err-invalid-data)
    
    (map-set ph-readings
      { reef-id: reef-id, reading-index: reading-index }
      {
        ph-value: ph-value,
        recorder: tx-sender,
        timestamp: stacks-block-height,
        validated: false
      }
    )
    (ok true)
  )
)

(define-public (submit-diver-survey
  (survey-id uint)
  (reef-id uint)
  (visibility uint)
  (water-quality uint)
  (fish-abundance uint)
  (notes (string-ascii 500))
)
  (begin
    (asserts! (is-authorized-source tx-sender) err-unauthorized)
    (asserts! (<= visibility u10) err-invalid-data)
    (asserts! (<= water-quality u10) err-invalid-data)
    (asserts! (<= fish-abundance u10) err-invalid-data)
    
    (map-set diver-surveys
      { survey-id: survey-id }
      {
        diver: tx-sender,
        reef-id: reef-id,
        visibility: visibility,
        water-quality: water-quality,
        fish-abundance: fish-abundance,
        notes: notes,
        timestamp: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Validation Functions
(define-public (validate-submission (submission-id uint))
  (let
    (
      (submission (unwrap! (map-get? data-submissions { submission-id: submission-id }) err-not-found))
      (validator-info (unwrap! (map-get? data-validators { validator: tx-sender }) err-unauthorized))
      (existing-validation (map-get? validation-records { submission-id: submission-id, validator: tx-sender }))
      (new-validation-count (+ (get validation-count submission) u1))
      (is-now-validated (>= new-validation-count (var-get validation-threshold)))
      (submitter (get submitter submission))
      (submitter-stats (default-to
        { total-submissions: u0, validated-submissions: u0, last-submission: u0 }
        (map-get? source-statistics { source: submitter })
      ))
    )
    (asserts! (get authorized validator-info) err-unauthorized)
    (asserts! (is-none existing-validation) err-already-submitted)
    
    (map-set validation-records
      { submission-id: submission-id, validator: tx-sender }
      { validated: true, timestamp: stacks-block-height }
    )
    
    (map-set data-submissions
      { submission-id: submission-id }
      (merge submission {
        validation-count: new-validation-count,
        validated: is-now-validated
      })
    )
    
    (map-set data-validators
      { validator: tx-sender }
      (merge validator-info {
        validations-count: (+ (get validations-count validator-info) u1)
      })
    )
    
    (if is-now-validated
      (map-set source-statistics
        { source: submitter }
        (merge submitter-stats {
          validated-submissions: (+ (get validated-submissions submitter-stats) u1)
        })
      )
      true
    )
    
    (ok is-now-validated)
  )
)

;; Read-only Functions
(define-read-only (get-submission (submission-id uint))
  (map-get? data-submissions { submission-id: submission-id })
)

(define-read-only (get-temperature-reading (reef-id uint) (reading-index uint))
  (map-get? temperature-readings { reef-id: reef-id, reading-index: reading-index })
)

(define-read-only (get-ph-reading (reef-id uint) (reading-index uint))
  (map-get? ph-readings { reef-id: reef-id, reading-index: reading-index })
)

(define-read-only (get-diver-survey (survey-id uint))
  (map-get? diver-surveys { survey-id: survey-id })
)

(define-read-only (get-source-statistics (source principal))
  (map-get? source-statistics { source: source })
)

(define-read-only (get-validator-info (validator principal))
  (map-get? data-validators { validator: validator })
)

(define-read-only (get-total-submissions)
  (ok (var-get data-submission-counter))
)

(define-read-only (get-validation-threshold)
  (ok (var-get validation-threshold))
)

(define-public (set-validation-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= new-threshold u1) err-invalid-data)
    (var-set validation-threshold new-threshold)
    (ok true)
  )
)

;; Initialize contract owner as authorized source and validator
(map-set authorized-data-sources 
  { source: contract-owner } 
  { authorized: true, source-type: u4 }
)
(map-set data-validators 
  { validator: contract-owner } 
  { authorized: true, validations-count: u0 }
)

;; title: marine-oracle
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

