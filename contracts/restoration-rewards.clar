;; restoration-rewards.clar
;; Tokenize coral transplanting, artificial reef deployment, and marine debris removal

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u500))
(define-constant err-not-found (err u501))
(define-constant err-invalid-data (err u502))
(define-constant err-unauthorized (err u503))
(define-constant err-already-claimed (err u504))

;; Activity types
(define-constant activity-coral-transplant u1)
(define-constant activity-artificial-reef u2)
(define-constant activity-debris-removal u3)
(define-constant activity-habitat-rehab u4)

;; Reward rates per unit
(define-constant transplant-reward u100000)
(define-constant reef-deployment-reward u5000000)
(define-constant debris-reward u50000)
(define-constant rehab-reward u2000000)

;; Data Variables
(define-data-var activity-counter uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var total-corals-transplanted uint u0)
(define-data-var total-debris-removed uint u0)

;; Data Maps
(define-map restoration-participants
  { participant: principal }
  {
    registered: bool,
    registration-date: uint,
    total-rewards: uint,
    impact-score: uint,
    active: bool
  }
)

(define-map restoration-activities
  { activity-id: uint }
  {
    participant: principal,
    activity-type: uint,
    quantity: uint,
    reef-id: uint,
    location: (string-ascii 100),
    description: (string-ascii 300),
    timestamp: uint,
    verified: bool,
    reward-amount: uint,
    reward-claimed: bool
  }
)

(define-map coral-transplants
  { transplant-id: uint }
  {
    participant: principal,
    reef-id: uint,
    coral-species: (string-ascii 50),
    quantity: uint,
    survival-rate: uint,
    transplant-date: uint,
    verified: bool
  }
)

(define-map artificial-reefs
  { reef-deployment-id: uint }
  {
    deployer: principal,
    location: (string-ascii 100),
    structure-type: (string-ascii 100),
    size: uint,
    deployment-date: uint,
    verified: bool
  }
)

(define-map debris-removal-records
  { removal-id: uint }
  {
    participant: principal,
    reef-id: uint,
    debris-type: (string-ascii 100),
    weight: uint,
    removal-date: uint,
    verified: bool
  }
)

(define-map habitat-rehabilitation
  { rehab-id: uint }
  {
    participant: principal,
    reef-id: uint,
    area-restored: uint,
    methods-used: (string-ascii 200),
    completion-date: uint,
    verified: bool
  }
)

(define-map authorized-verifiers
  { verifier: principal }
  { authorized: bool, verifications-made: uint }
)

(define-map participant-statistics
  { participant: principal }
  {
    transplants: uint,
    deployments: uint,
    removals: uint,
    rehabilitations: uint,
    last-activity: uint
  }
)

(define-map impact-metrics
  { participant: principal }
  {
    total-corals: uint,
    total-debris-kg: uint,
    total-area-restored: uint,
    environmental-score: uint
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
      (existing (map-get? restoration-participants { participant: tx-sender }))
    )
    (asserts! (is-none existing) err-invalid-data)
    (map-set restoration-participants
      { participant: tx-sender }
      {
        registered: true,
        registration-date: stacks-block-height,
        total-rewards: u0,
        impact-score: u0,
        active: true
      }
    )
    (ok true)
  )
)

;; Activity Recording Functions
(define-public (record-coral-transplant
  (transplant-id uint)
  (reef-id uint)
  (coral-species (string-ascii 50))
  (quantity uint)
)
  (let
    (
      (participant-info (unwrap! (map-get? restoration-participants { participant: tx-sender }) err-not-found))
    )
    (asserts! (get active participant-info) err-unauthorized)
    (asserts! (> quantity u0) err-invalid-data)
    
    (map-set coral-transplants
      { transplant-id: transplant-id }
      {
        participant: tx-sender,
        reef-id: reef-id,
        coral-species: coral-species,
        quantity: quantity,
        survival-rate: u0,
        transplant-date: stacks-block-height,
        verified: false
      }
    )
    (ok true)
  )
)

(define-public (record-artificial-reef-deployment
  (deployment-id uint)
  (location (string-ascii 100))
  (structure-type (string-ascii 100))
  (size uint)
)
  (let
    (
      (participant-info (unwrap! (map-get? restoration-participants { participant: tx-sender }) err-not-found))
    )
    (asserts! (get active participant-info) err-unauthorized)
    (asserts! (> size u0) err-invalid-data)
    
    (map-set artificial-reefs
      { reef-deployment-id: deployment-id }
      {
        deployer: tx-sender,
        location: location,
        structure-type: structure-type,
        size: size,
        deployment-date: stacks-block-height,
        verified: false
      }
    )
    (ok true)
  )
)

(define-public (record-debris-removal
  (removal-id uint)
  (reef-id uint)
  (debris-type (string-ascii 100))
  (weight uint)
)
  (let
    (
      (participant-info (unwrap! (map-get? restoration-participants { participant: tx-sender }) err-not-found))
    )
    (asserts! (get active participant-info) err-unauthorized)
    (asserts! (> weight u0) err-invalid-data)
    
    (map-set debris-removal-records
      { removal-id: removal-id }
      {
        participant: tx-sender,
        reef-id: reef-id,
        debris-type: debris-type,
        weight: weight,
        removal-date: stacks-block-height,
        verified: false
      }
    )
    (ok true)
  )
)

(define-public (record-habitat-rehabilitation
  (rehab-id uint)
  (reef-id uint)
  (area-restored uint)
  (methods-used (string-ascii 200))
)
  (let
    (
      (participant-info (unwrap! (map-get? restoration-participants { participant: tx-sender }) err-not-found))
    )
    (asserts! (get active participant-info) err-unauthorized)
    (asserts! (> area-restored u0) err-invalid-data)
    
    (map-set habitat-rehabilitation
      { rehab-id: rehab-id }
      {
        participant: tx-sender,
        reef-id: reef-id,
        area-restored: area-restored,
        methods-used: methods-used,
        completion-date: stacks-block-height,
        verified: false
      }
    )
    (ok true)
  )
)

;; Verification Functions
(define-public (verify-activity
  (activity-id uint)
  (activity-type uint)
  (approved bool)
)
  (let
    (
      (activity (unwrap! (map-get? restoration-activities { activity-id: activity-id }) err-not-found))
      (verifier-info (unwrap! (map-get? authorized-verifiers { verifier: tx-sender }) err-unauthorized))
      (reward-amount (calculate-reward activity-type (get quantity activity)))
      (participant (get participant activity))
      (participant-info (unwrap! (map-get? restoration-participants { participant: participant }) err-not-found))
    )
    (asserts! (get authorized verifier-info) err-unauthorized)
    (asserts! (not (get verified activity)) err-invalid-data)
    
    (map-set restoration-activities
      { activity-id: activity-id }
      (merge activity {
        verified: approved,
        reward-amount: (if approved reward-amount u0)
      })
    )
    
    (map-set authorized-verifiers
      { verifier: tx-sender }
      (merge verifier-info {
        verifications-made: (+ (get verifications-made verifier-info) u1)
      })
    )
    
    (ok approved)
  )
)

(define-public (verify-transplant (transplant-id uint) (survival-rate uint))
  (let
    (
      (transplant (unwrap! (map-get? coral-transplants { transplant-id: transplant-id }) err-not-found))
    )
    (asserts! (is-authorized-verifier tx-sender) err-unauthorized)
    (asserts! (<= survival-rate u100) err-invalid-data)
    
    (map-set coral-transplants
      { transplant-id: transplant-id }
      (merge transplant {
        verified: true,
        survival-rate: survival-rate
      })
    )
    (var-set total-corals-transplanted (+ (var-get total-corals-transplanted) (get quantity transplant)))
    (ok true)
  )
)

;; Reward Claiming Functions
(define-public (submit-and-claim-activity
  (activity-type uint)
  (quantity uint)
  (reef-id uint)
  (location (string-ascii 100))
  (description (string-ascii 300))
)
  (let
    (
      (activity-id (+ (var-get activity-counter) u1))
      (reward-amount (calculate-reward activity-type quantity))
      (participant-info (unwrap! (map-get? restoration-participants { participant: tx-sender }) err-not-found))
      (current-stats (default-to
        { transplants: u0, deployments: u0, removals: u0, rehabilitations: u0, last-activity: u0 }
        (map-get? participant-statistics { participant: tx-sender })
      ))
      (current-impact (default-to
        { total-corals: u0, total-debris-kg: u0, total-area-restored: u0, environmental-score: u0 }
        (map-get? impact-metrics { participant: tx-sender })
      ))
    )
    (asserts! (get active participant-info) err-unauthorized)
    (asserts! (>= activity-type u1) err-invalid-data)
    (asserts! (<= activity-type u4) err-invalid-data)
    (asserts! (> quantity u0) err-invalid-data)
    
    (map-set restoration-activities
      { activity-id: activity-id }
      {
        participant: tx-sender,
        activity-type: activity-type,
        quantity: quantity,
        reef-id: reef-id,
        location: location,
        description: description,
        timestamp: stacks-block-height,
        verified: false,
        reward-amount: reward-amount,
        reward-claimed: false
      }
    )
    
    (map-set participant-statistics
      { participant: tx-sender }
      (merge current-stats {
        transplants: (if (is-eq activity-type activity-coral-transplant) (+ (get transplants current-stats) u1) (get transplants current-stats)),
        deployments: (if (is-eq activity-type activity-artificial-reef) (+ (get deployments current-stats) u1) (get deployments current-stats)),
        removals: (if (is-eq activity-type activity-debris-removal) (+ (get removals current-stats) u1) (get removals current-stats)),
        rehabilitations: (if (is-eq activity-type activity-habitat-rehab) (+ (get rehabilitations current-stats) u1) (get rehabilitations current-stats)),
        last-activity: stacks-block-height
      })
    )
    
    (map-set impact-metrics
      { participant: tx-sender }
      (merge current-impact {
        total-corals: (if (is-eq activity-type activity-coral-transplant) (+ (get total-corals current-impact) quantity) (get total-corals current-impact)),
        total-debris-kg: (if (is-eq activity-type activity-debris-removal) (+ (get total-debris-kg current-impact) quantity) (get total-debris-kg current-impact)),
        environmental-score: (+ (get environmental-score current-impact) (/ reward-amount u10000))
      })
    )
    
    (var-set activity-counter activity-id)
    (ok activity-id)
  )
)

(define-public (claim-activity-reward (activity-id uint))
  (let
    (
      (activity (unwrap! (map-get? restoration-activities { activity-id: activity-id }) err-not-found))
      (participant-info (unwrap! (map-get? restoration-participants { participant: tx-sender }) err-not-found))
    )
    (asserts! (is-eq (get participant activity) tx-sender) err-unauthorized)
    (asserts! (get verified activity) err-unauthorized)
    (asserts! (not (get reward-claimed activity)) err-already-claimed)
    
    (map-set restoration-activities
      { activity-id: activity-id }
      (merge activity { reward-claimed: true })
    )
    
    (map-set restoration-participants
      { participant: tx-sender }
      (merge participant-info {
        total-rewards: (+ (get total-rewards participant-info) (get reward-amount activity)),
        impact-score: (+ (get impact-score participant-info) u10)
      })
    )
    
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) (get reward-amount activity)))
    (ok (get reward-amount activity))
  )
)

;; Read-only Functions
(define-read-only (get-participant-info (participant principal))
  (map-get? restoration-participants { participant: participant })
)

(define-read-only (get-activity (activity-id uint))
  (map-get? restoration-activities { activity-id: activity-id })
)

(define-read-only (get-transplant (transplant-id uint))
  (map-get? coral-transplants { transplant-id: transplant-id })
)

(define-read-only (get-reef-deployment (deployment-id uint))
  (map-get? artificial-reefs { reef-deployment-id: deployment-id })
)

(define-read-only (get-debris-removal (removal-id uint))
  (map-get? debris-removal-records { removal-id: removal-id })
)

(define-read-only (get-rehabilitation (rehab-id uint))
  (map-get? habitat-rehabilitation { rehab-id: rehab-id })
)

(define-read-only (get-participant-stats (participant principal))
  (map-get? participant-statistics { participant: participant })
)

(define-read-only (get-impact-metrics (participant principal))
  (map-get? impact-metrics { participant: participant })
)

(define-read-only (get-total-rewards)
  (ok (var-get total-rewards-distributed))
)

(define-read-only (get-total-corals-transplanted)
  (ok (var-get total-corals-transplanted))
)

;; Private helper function
(define-private (calculate-reward (activity-type uint) (quantity uint))
  (if (is-eq activity-type activity-coral-transplant)
    (* quantity transplant-reward)
    (if (is-eq activity-type activity-artificial-reef)
      (* quantity reef-deployment-reward)
      (if (is-eq activity-type activity-debris-removal)
        (* quantity debris-reward)
        (* quantity rehab-reward)
      )
    )
  )
)

;; Initialize contract owner as authorized verifier
(map-set authorized-verifiers
  { verifier: contract-owner }
  { authorized: true, verifications-made: u0 }
)

;; title: restoration-rewards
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

