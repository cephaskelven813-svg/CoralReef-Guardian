;; fishery-payments.clar
;; Compensate fishing communities for no-take zones, sustainable gear, and patrol participation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-invalid-data (err u402))
(define-constant err-unauthorized (err u403))
(define-constant err-insufficient-funds (err u404))
(define-constant err-already-claimed (err u405))

;; Payment types
(define-constant payment-no-take-zone u1)
(define-constant payment-sustainable-gear u2)
(define-constant payment-patrol-participation u3)
(define-constant payment-community-bonus u4)

;; Payment rates (in micro-STX)
(define-constant no-take-rate u1000000)
(define-constant sustainable-gear-rate u500000)
(define-constant patrol-rate u750000)
(define-constant community-rate u1500000)

;; Data Variables
(define-data-var payment-counter uint u0)
(define-data-var total-payments-made uint u0)
(define-data-var contract-balance uint u0)

;; Data Maps
(define-map fishery-participants
  { participant: principal }
  {
    registered: bool,
    registration-date: uint,
    total-earned: uint,
    compliance-score: uint,
    active: bool
  }
)

(define-map payment-records
  { payment-id: uint }
  {
    recipient: principal,
    payment-type: uint,
    amount: uint,
    reef-id: uint,
    description: (string-ascii 200),
    timestamp: uint,
    processed: bool
  }
)

(define-map no-take-compliance
  { participant: principal, period: uint }
  {
    compliant: bool,
    days-complied: uint,
    verified-by: principal,
    payment-claimed: bool
  }
)

(define-map sustainable-gear-adoption
  { participant: principal }
  {
    gear-type: (string-ascii 100),
    adoption-date: uint,
    verified: bool,
    payment-received: bool
  }
)

(define-map patrol-participation
  { participant: principal, patrol-id: uint }
  {
    hours-participated: uint,
    date: uint,
    verified-by: principal,
    payment-claimed: bool
  }
)

(define-map authorized-verifiers
  { verifier: principal }
  { authorized: bool, verifications-made: uint }
)

(define-map community-bonuses
  { community: principal, period: uint }
  {
    bonus-amount: uint,
    reason: (string-ascii 200),
    distributed: bool,
    timestamp: uint
  }
)

(define-map participant-statistics
  { participant: principal }
  {
    no-take-payments: uint,
    gear-payments: uint,
    patrol-payments: uint,
    bonus-payments: uint,
    last-payment: uint
  }
)

;; Authorization Functions
(define-public (authorize-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers
      { verifier: verifier }
      { authorized: true, verifications-made: u0 }
    ))
  )
)

(define-public (revoke-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers
      { verifier: verifier }
      { authorized: false, verifications-made: u0 }
    ))
  )
)

(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false
    (get authorized (map-get? authorized-verifiers { verifier: verifier }))
  )
)

;; Participant Registration
(define-public (register-participant)
  (let
    (
      (existing (map-get? fishery-participants { participant: tx-sender }))
    )
    (asserts! (is-none existing) err-invalid-data)
    (map-set fishery-participants
      { participant: tx-sender }
      {
        registered: true,
        registration-date: stacks-block-height,
        total-earned: u0,
        compliance-score: u100,
        active: true
      }
    )
    (ok true)
  )
)

;; Compliance Recording
(define-public (record-no-take-compliance
  (participant principal)
  (period uint)
  (days-complied uint)
)
  (let
    (
      (verifier-info (unwrap! (map-get? authorized-verifiers { verifier: tx-sender }) err-unauthorized))
    )
    (asserts! (get authorized verifier-info) err-unauthorized)
    (asserts! (<= days-complied u365) err-invalid-data)
    
    (map-set no-take-compliance
      { participant: participant, period: period }
      {
        compliant: true,
        days-complied: days-complied,
        verified-by: tx-sender,
        payment-claimed: false
      }
    )
    
    (map-set authorized-verifiers
      { verifier: tx-sender }
      (merge verifier-info {
        verifications-made: (+ (get verifications-made verifier-info) u1)
      })
    )
    (ok true)
  )
)

(define-public (verify-sustainable-gear
  (participant principal)
  (gear-type (string-ascii 100))
)
  (begin
    (asserts! (is-authorized-verifier tx-sender) err-unauthorized)
    (map-set sustainable-gear-adoption
      { participant: participant }
      {
        gear-type: gear-type,
        adoption-date: stacks-block-height,
        verified: true,
        payment-received: false
      }
    )
    (ok true)
  )
)

(define-public (record-patrol-participation
  (participant principal)
  (patrol-id uint)
  (hours-participated uint)
)
  (begin
    (asserts! (is-authorized-verifier tx-sender) err-unauthorized)
    (asserts! (<= hours-participated u24) err-invalid-data)
    
    (map-set patrol-participation
      { participant: participant, patrol-id: patrol-id }
      {
        hours-participated: hours-participated,
        date: stacks-block-height,
        verified-by: tx-sender,
        payment-claimed: false
      }
    )
    (ok true)
  )
)

;; Payment Functions
(define-public (claim-no-take-payment (period uint))
  (let
    (
      (compliance (unwrap! (map-get? no-take-compliance { participant: tx-sender, period: period }) err-not-found))
      (participant-info (unwrap! (map-get? fishery-participants { participant: tx-sender }) err-not-found))
      (payment-amount (* no-take-rate (get days-complied compliance)))
      (payment-id (+ (var-get payment-counter) u1))
      (current-stats (default-to
        { no-take-payments: u0, gear-payments: u0, patrol-payments: u0, bonus-payments: u0, last-payment: u0 }
        (map-get? participant-statistics { participant: tx-sender })
      ))
    )
    (asserts! (get compliant compliance) err-unauthorized)
    (asserts! (not (get payment-claimed compliance)) err-already-claimed)
    (asserts! (get active participant-info) err-unauthorized)
    
    (map-set no-take-compliance
      { participant: tx-sender, period: period }
      (merge compliance { payment-claimed: true })
    )
    
    (map-set payment-records
      { payment-id: payment-id }
      {
        recipient: tx-sender,
        payment-type: payment-no-take-zone,
        amount: payment-amount,
        reef-id: u0,
        description: "No-take zone compliance payment",
        timestamp: stacks-block-height,
        processed: true
      }
    )
    
    (map-set fishery-participants
      { participant: tx-sender }
      (merge participant-info {
        total-earned: (+ (get total-earned participant-info) payment-amount)
      })
    )
    
    (map-set participant-statistics
      { participant: tx-sender }
      (merge current-stats {
        no-take-payments: (+ (get no-take-payments current-stats) u1),
        last-payment: stacks-block-height
      })
    )
    
    (var-set payment-counter payment-id)
    (var-set total-payments-made (+ (var-get total-payments-made) payment-amount))
    (ok payment-amount)
  )
)

(define-public (claim-gear-payment)
  (let
    (
      (gear-info (unwrap! (map-get? sustainable-gear-adoption { participant: tx-sender }) err-not-found))
      (participant-info (unwrap! (map-get? fishery-participants { participant: tx-sender }) err-not-found))
      (payment-id (+ (var-get payment-counter) u1))
      (current-stats (default-to
        { no-take-payments: u0, gear-payments: u0, patrol-payments: u0, bonus-payments: u0, last-payment: u0 }
        (map-get? participant-statistics { participant: tx-sender })
      ))
    )
    (asserts! (get verified gear-info) err-unauthorized)
    (asserts! (not (get payment-received gear-info)) err-already-claimed)
    (asserts! (get active participant-info) err-unauthorized)
    
    (map-set sustainable-gear-adoption
      { participant: tx-sender }
      (merge gear-info { payment-received: true })
    )
    
    (map-set payment-records
      { payment-id: payment-id }
      {
        recipient: tx-sender,
        payment-type: payment-sustainable-gear,
        amount: sustainable-gear-rate,
        reef-id: u0,
        description: "Sustainable gear adoption payment",
        timestamp: stacks-block-height,
        processed: true
      }
    )
    
    (map-set fishery-participants
      { participant: tx-sender }
      (merge participant-info {
        total-earned: (+ (get total-earned participant-info) sustainable-gear-rate)
      })
    )
    
    (map-set participant-statistics
      { participant: tx-sender }
      (merge current-stats {
        gear-payments: (+ (get gear-payments current-stats) u1),
        last-payment: stacks-block-height
      })
    )
    
    (var-set payment-counter payment-id)
    (var-set total-payments-made (+ (var-get total-payments-made) sustainable-gear-rate))
    (ok sustainable-gear-rate)
  )
)

(define-public (claim-patrol-payment (patrol-id uint))
  (let
    (
      (patrol-info (unwrap! (map-get? patrol-participation { participant: tx-sender, patrol-id: patrol-id }) err-not-found))
      (participant-info (unwrap! (map-get? fishery-participants { participant: tx-sender }) err-not-found))
      (payment-amount (* patrol-rate (get hours-participated patrol-info)))
      (payment-id (+ (var-get payment-counter) u1))
      (current-stats (default-to
        { no-take-payments: u0, gear-payments: u0, patrol-payments: u0, bonus-payments: u0, last-payment: u0 }
        (map-get? participant-statistics { participant: tx-sender })
      ))
    )
    (asserts! (not (get payment-claimed patrol-info)) err-already-claimed)
    (asserts! (get active participant-info) err-unauthorized)
    
    (map-set patrol-participation
      { participant: tx-sender, patrol-id: patrol-id }
      (merge patrol-info { payment-claimed: true })
    )
    
    (map-set payment-records
      { payment-id: payment-id }
      {
        recipient: tx-sender,
        payment-type: payment-patrol-participation,
        amount: payment-amount,
        reef-id: u0,
        description: "Patrol participation payment",
        timestamp: stacks-block-height,
        processed: true
      }
    )
    
    (map-set fishery-participants
      { participant: tx-sender }
      (merge participant-info {
        total-earned: (+ (get total-earned participant-info) payment-amount)
      })
    )
    
    (map-set participant-statistics
      { participant: tx-sender }
      (merge current-stats {
        patrol-payments: (+ (get patrol-payments current-stats) u1),
        last-payment: stacks-block-height
      })
    )
    
    (var-set payment-counter payment-id)
    (var-set total-payments-made (+ (var-get total-payments-made) payment-amount))
    (ok payment-amount)
  )
)

;; Read-only Functions
(define-read-only (get-participant-info (participant principal))
  (map-get? fishery-participants { participant: participant })
)

(define-read-only (get-payment-record (payment-id uint))
  (map-get? payment-records { payment-id: payment-id })
)

(define-read-only (get-compliance-record (participant principal) (period uint))
  (map-get? no-take-compliance { participant: participant, period: period })
)

(define-read-only (get-gear-adoption (participant principal))
  (map-get? sustainable-gear-adoption { participant: participant })
)

(define-read-only (get-patrol-record (participant principal) (patrol-id uint))
  (map-get? patrol-participation { participant: participant, patrol-id: patrol-id })
)

(define-read-only (get-participant-stats (participant principal))
  (map-get? participant-statistics { participant: participant })
)

(define-read-only (get-total-payments)
  (ok (var-get total-payments-made))
)

;; Initialize contract owner as authorized verifier
(map-set authorized-verifiers
  { verifier: contract-owner }
  { authorized: true, verifications-made: u0 }
)

;; title: fishery-payments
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

