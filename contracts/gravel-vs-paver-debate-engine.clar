;; Gravel vs Paver Debate Engine
;; Keeps pros/cons balanced so the decision never converges

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-list-full (err u104))

;; Data Variables
(define-data-var debate-active bool true)
(define-data-var total-votes uint u0)
(define-data-var gravel-score uint u50)
(define-data-var paver-score uint u50)
(define-data-var equilibrium-factor uint u100)
(define-data-var debate-rounds uint u0)

;; Data Maps
(define-map gravel-pros uint {id: uint, description: (string-ascii 256), weight: uint, votes: uint})
(define-map gravel-cons uint {id: uint, description: (string-ascii 256), weight: uint, votes: uint})
(define-map paver-pros uint {id: uint, description: (string-ascii 256), weight: uint, votes: uint})
(define-map paver-cons uint {id: uint, description: (string-ascii 256), weight: uint, votes: uint})
(define-map user-votes principal {gravel-vote: bool, paver-vote: bool, last-round: uint})
(define-map cost-matrix {material: (string-ascii 20), factor: (string-ascii 30)} uint)
(define-map debate-history uint {round: uint, gravel-score: uint, paver-score: uint, timestamp: uint})

;; List counters
(define-data-var gravel-pros-count uint u0)
(define-data-var gravel-cons-count uint u0)
(define-data-var paver-pros-count uint u0)
(define-data-var paver-cons-count uint u0)

;; Initialize cost matrix
(map-set cost-matrix {material: "gravel", factor: "installation"} u50)
(map-set cost-matrix {material: "gravel", factor: "maintenance"} u70)
(map-set cost-matrix {material: "gravel", factor: "durability"} u60)
(map-set cost-matrix {material: "paver", factor: "installation"} u90)
(map-set cost-matrix {material: "paver", factor: "maintenance"} u40)
(map-set cost-matrix {material: "paver", factor: "durability"} u95)

;; Private Functions
(define-private (rebalance-scores)
  (let
    (
      (gravel (var-get gravel-score))
      (paver (var-get paver-score))
      (diff (if (> gravel paver) (- gravel paver) (- paver gravel)))
      (adjustment (/ diff u2))
    )
    (if (> gravel paver)
      (begin
        (var-set gravel-score (- gravel adjustment))
        (var-set paver-score (+ paver adjustment))
      )
      (begin
        (var-set paver-score (- paver adjustment))
        (var-set gravel-score (+ gravel adjustment))
      )
    )
    (ok true)
  )
)

(define-private (record-debate-round)
  (let
    (
      (round (+ (var-get debate-rounds) u1))
    )
    (map-set debate-history round {
      round: round,
      gravel-score: (var-get gravel-score),
      paver-score: (var-get paver-score),
      timestamp: burn-block-height
    })
    (var-set debate-rounds round)
    (ok round)
  )
)

;; Public Functions
(define-public (add-gravel-pro (description (string-ascii 256)) (weight uint))
  (let
    (
      (id (+ (var-get gravel-pros-count) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (len description) u0) err-invalid-input)
    (map-set gravel-pros id {
      id: id,
      description: description,
      weight: weight,
      votes: u0
    })
    (var-set gravel-pros-count id)
    (var-set gravel-score (+ (var-get gravel-score) weight))
    (ok id)
  )
)

(define-public (add-gravel-con (description (string-ascii 256)) (weight uint))
  (let
    (
      (id (+ (var-get gravel-cons-count) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (len description) u0) err-invalid-input)
    (map-set gravel-cons id {
      id: id,
      description: description,
      weight: weight,
      votes: u0
    })
    (var-set gravel-cons-count id)
    (var-set gravel-score (- (var-get gravel-score) weight))
    (ok id)
  )
)

(define-public (add-paver-pro (description (string-ascii 256)) (weight uint))
  (let
    (
      (id (+ (var-get paver-pros-count) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (len description) u0) err-invalid-input)
    (map-set paver-pros id {
      id: id,
      description: description,
      weight: weight,
      votes: u0
    })
    (var-set paver-pros-count id)
    (var-set paver-score (+ (var-get paver-score) weight))
    (ok id)
  )
)

(define-public (add-paver-con (description (string-ascii 256)) (weight uint))
  (let
    (
      (id (+ (var-get paver-cons-count) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (len description) u0) err-invalid-input)
    (map-set paver-cons id {
      id: id,
      description: description,
      weight: weight,
      votes: u0
    })
    (var-set paver-cons-count id)
    (var-set paver-score (- (var-get paver-score) weight))
    (ok id)
  )
)

(define-public (vote-for-material (prefer-gravel bool))
  (let
    (
      (voter-data (default-to {gravel-vote: false, paver-vote: false, last-round: u0}
                              (map-get? user-votes tx-sender)))
      (current-round (var-get debate-rounds))
    )
    (asserts! (var-get debate-active) err-invalid-input)
    (asserts! (not (is-eq (get last-round voter-data) current-round)) err-already-voted)
    
    (map-set user-votes tx-sender {
      gravel-vote: prefer-gravel,
      paver-vote: (not prefer-gravel),
      last-round: current-round
    })
    
    (var-set total-votes (+ (var-get total-votes) u1))
    
    (if prefer-gravel
      (var-set gravel-score (+ (var-get gravel-score) u5))
      (var-set paver-score (+ (var-get paver-score) u5))
    )
    
    (record-debate-round)
  )
)

(define-public (update-cost-factor (material (string-ascii 20)) (factor (string-ascii 30)) (value uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= value u100) err-invalid-input)
    (ok (map-set cost-matrix {material: material, factor: factor} value))
  )
)

(define-public (toggle-debate)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set debate-active (not (var-get debate-active))))
  )
)

(define-public (reset-debate)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set gravel-score u50)
    (var-set paver-score u50)
    (var-set total-votes u0)
    (var-set debate-rounds u0)
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-debate-score)
  (ok {
    gravel: (var-get gravel-score),
    paver: (var-get paver-score),
    total-votes: (var-get total-votes),
    active: (var-get debate-active)
  })
)

(define-read-only (get-gravel-pro (id uint))
  (ok (map-get? gravel-pros id))
)

(define-read-only (get-gravel-con (id uint))
  (ok (map-get? gravel-cons id))
)

(define-read-only (get-paver-pro (id uint))
  (ok (map-get? paver-pros id))
)

(define-read-only (get-paver-con (id uint))
  (ok (map-get? paver-cons id))
)

(define-read-only (get-cost-factor (material (string-ascii 20)) (factor (string-ascii 30)))
  (ok (map-get? cost-matrix {material: material, factor: factor}))
)

(define-read-only (get-user-vote (user principal))
  (ok (map-get? user-votes user))
)

(define-read-only (get-debate-history (round uint))
  (ok (map-get? debate-history round))
)

(define-read-only (get-current-round)
  (ok (var-get debate-rounds))
)

(define-read-only (get-list-counts)
  (ok {
    gravel-pros: (var-get gravel-pros-count),
    gravel-cons: (var-get gravel-cons-count),
    paver-pros: (var-get paver-pros-count),
    paver-cons: (var-get paver-cons-count)
  })
)

(define-read-only (calculate-total-cost (material (string-ascii 20)) (area uint))
  (let
    (
      (install (default-to u0 (map-get? cost-matrix {material: material, factor: "installation"})))
      (maintain (default-to u0 (map-get? cost-matrix {material: material, factor: "maintenance"})))
      (total-factor (+ install maintain))
    )
    (ok (* area total-factor))
  )
)

(define-read-only (get-equilibrium-state)
  (let
    (
      (gravel (var-get gravel-score))
      (paver (var-get paver-score))
      (diff (if (> gravel paver) (- gravel paver) (- paver gravel)))
    )
    (ok {
      difference: diff,
      balanced: (<= diff u10),
      leader: (if (> gravel paver) "gravel" "paver")
    })
  )
)

;; title: gravel-vs-paver-debate-engine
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

