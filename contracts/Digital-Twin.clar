;; Digital Twin Contract - On-chain autonomous decision makers for DAOs

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-twin-not-found (err u102))
(define-constant err-invalid-proposal (err u103))
(define-constant err-invalid-name (err u104))
(define-constant err-invalid-voting-power (err u105))
(define-constant err-invalid-description (err u106))
(define-constant err-already-voted (err u107))
(define-constant err-invalid-reasoning (err u108))
(define-constant err-invalid-twin-id (err u109))
(define-constant err-invalid-proposal-id (err u110))

;; Data Variables
(define-data-var next-twin-id uint u1)

;; Data Maps
(define-map digital-twins
  { twin-id: uint }
  {
    owner: principal,
    name: (string-ascii 50),
    voting-power: uint,
    active: bool,
    created-at: uint
  }
)

(define-map twin-decisions
  { twin-id: uint, proposal-id: uint }
  {
    vote: bool,
    reasoning: (string-ascii 500),
    timestamp: uint
  }
)

(define-map dao-proposals
  { proposal-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 1000),
    creator: principal,
    yes-votes: uint,
    no-votes: uint,
    active: bool,
    created-at: uint
  }
)

;; Public Functions

;; Create a new digital twin
(define-public (create-digital-twin (name (string-ascii 50)) (voting-power uint))
  (let
    (
      (twin-id (var-get next-twin-id))
    )
    ;; Validate inputs
    (asserts! (> (len name) u0) err-invalid-name)
    (asserts! (<= (len name) u50) err-invalid-name)
    (asserts! (> voting-power u0) err-invalid-voting-power)
    (asserts! (<= voting-power u1000000) err-invalid-voting-power)

    (map-set digital-twins
      { twin-id: twin-id }
      {
        owner: tx-sender,
        name: name,
        voting-power: voting-power,
        active: true,
        created-at: block-height
      }
    )
    (var-set next-twin-id (+ twin-id u1))
    (ok twin-id)
  )
)

;; Create a DAO proposal
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 1000)))
  (let
    (
      (proposal-id (+ block-height (len title)))
    )
    ;; Validate inputs
    (asserts! (> (len title) u0) err-invalid-proposal)
    (asserts! (<= (len title) u100) err-invalid-proposal)
    (asserts! (> (len description) u0) err-invalid-description)
    (asserts! (<= (len description) u1000) err-invalid-description)

    (map-set dao-proposals
      { proposal-id: proposal-id }
      {
        title: title,
        description: description,
        creator: tx-sender,
        yes-votes: u0,
        no-votes: u0,
        active: true,
        created-at: block-height
      }
    )
    (ok proposal-id)
  )
)

;; Digital twin makes autonomous decision on a proposal
(define-public (twin-vote (twin-id uint) (proposal-id uint) (vote bool) (reasoning (string-ascii 500)))
  (let
    (
      (twin (unwrap! (map-get? digital-twins { twin-id: twin-id }) err-twin-not-found))
      (proposal (unwrap! (map-get? dao-proposals { proposal-id: proposal-id }) err-invalid-proposal))
    )
    ;; Validate inputs and state
    (asserts! (> twin-id u0) err-invalid-twin-id)
    (asserts! (< twin-id (var-get next-twin-id)) err-invalid-twin-id)
    (asserts! (> proposal-id u0) err-invalid-proposal-id)
    (asserts! (> (len reasoning) u0) err-invalid-reasoning)
    (asserts! (<= (len reasoning) u500) err-invalid-reasoning)
    (asserts! (is-eq (get owner twin) tx-sender) err-unauthorized)
    (asserts! (get active twin) err-unauthorized)
    (asserts! (get active proposal) err-invalid-proposal)
    (asserts! (is-none (map-get? twin-decisions { twin-id: twin-id, proposal-id: proposal-id })) err-already-voted)

    ;; Record the decision
    (map-set twin-decisions
      { twin-id: twin-id, proposal-id: proposal-id }
      {
        vote: vote,
        reasoning: reasoning,
        timestamp: block-height
      }
    )

    ;; Update proposal vote counts
    (if vote
      (map-set dao-proposals
        { proposal-id: proposal-id }
        (merge proposal { yes-votes: (+ (get yes-votes proposal) (get voting-power twin)) })
      )
      (map-set dao-proposals
        { proposal-id: proposal-id }
        (merge proposal { no-votes: (+ (get no-votes proposal) (get voting-power twin)) })
      )
    )

    (ok true)
  )
)

;; Deactivate a digital twin
(define-public (deactivate-twin (twin-id uint))
  (let
    (
      (twin (unwrap! (map-get? digital-twins { twin-id: twin-id }) err-twin-not-found))
    )
    ;; Validate twin-id
    (asserts! (> twin-id u0) err-invalid-twin-id)
    (asserts! (< twin-id (var-get next-twin-id)) err-invalid-twin-id)
    (asserts! (is-eq (get owner twin) tx-sender) err-unauthorized)
    (map-set digital-twins
      { twin-id: twin-id }
      (merge twin { active: false })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get digital twin information
(define-read-only (get-digital-twin (twin-id uint))
  (map-get? digital-twins { twin-id: twin-id })
)

;; Get proposal information
(define-read-only (get-proposal (proposal-id uint))
  (map-get? dao-proposals { proposal-id: proposal-id })
)

;; Get twin's decision on a specific proposal
(define-read-only (get-twin-decision (twin-id uint) (proposal-id uint))
  (map-get? twin-decisions { twin-id: twin-id, proposal-id: proposal-id })
)

;; Check if twin has voted on a proposal
(define-read-only (has-twin-voted (twin-id uint) (proposal-id uint))
  (is-some (map-get? twin-decisions { twin-id: twin-id, proposal-id: proposal-id }))
)

;; Get current twin ID counter
(define-read-only (get-next-twin-id)
  (var-get next-twin-id)
)

