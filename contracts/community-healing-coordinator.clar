;; Community Healing Coordinator Smart Contract
;; Manages holistic healing practitioner coordination, traditional healing practice preservation,
;; community wellness tracking, and trauma-informed community support programs

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-inactive (err u105))
(define-constant err-capacity-reached (err u106))

;; Data Variables
(define-data-var platform-active bool true)
(define-data-var total-practitioners uint u0)
(define-data-var total-sessions uint u0)
(define-data-var total-healing-circles uint u0)
(define-data-var wellness-index uint u500) ;; Scale 0-1000

;; Data Maps

;; Practitioner Registry
(define-map practitioners
    principal
    {
        name: (string-ascii 100),
        specialization: (string-ascii 100),
        credentials: (string-ascii 200),
        active: bool,
        session-count: uint,
        rating: uint, ;; Scale 0-100
        joined-at: uint
    }
)

;; Healing Sessions
(define-map healing-sessions
    uint
    {
        practitioner: principal,
        session-type: (string-ascii 50),
        participant-count: uint,
        scheduled-at: uint,
        completed: bool,
        outcome-rating: uint,
        notes: (string-ascii 500)
    }
)

;; Traditional Healing Practices
(define-map traditional-practices
    uint
    {
        practice-name: (string-ascii 100),
        origin: (string-ascii 100),
        description: (string-ascii 500),
        documented-by: principal,
        preserved-at: uint,
        usage-count: uint
    }
)

;; Healing Circles
(define-map healing-circles
    uint
    {
        facilitator: principal,
        topic: (string-ascii 200),
        max-participants: uint,
        current-participants: uint,
        scheduled-date: uint,
        active: bool,
        completed: bool
    }
)

;; Wellness Tracking
(define-map community-wellness
    principal
    {
        wellness-score: uint, ;; Scale 0-100
        sessions-attended: uint,
        circles-joined: uint,
        last-assessment: uint,
        improvement-trend: int
    }
)

;; Resource Allocation
(define-map resource-allocations
    uint
    {
        resource-type: (string-ascii 50),
        allocated-to: principal,
        amount: uint,
        allocated-at: uint,
        purpose: (string-ascii 200)
    }
)

;; Trauma Recovery Programs
(define-map trauma-programs
    uint
    {
        program-name: (string-ascii 100),
        coordinator: principal,
        participants: uint,
        start-date: uint,
        duration-weeks: uint,
        active: bool,
        success-rate: uint
    }
)

;; Read-only functions

(define-read-only (get-practitioner (practitioner principal))
    (ok (map-get? practitioners practitioner))
)

(define-read-only (get-healing-session (session-id uint))
    (ok (map-get? healing-sessions session-id))
)

(define-read-only (get-traditional-practice (practice-id uint))
    (ok (map-get? traditional-practices practice-id))
)

(define-read-only (get-healing-circle (circle-id uint))
    (ok (map-get? healing-circles circle-id))
)

(define-read-only (get-wellness-data (member principal))
    (ok (map-get? community-wellness member))
)

(define-read-only (get-trauma-program (program-id uint))
    (ok (map-get? trauma-programs program-id))
)

(define-read-only (get-platform-stats)
    (ok {
        active: (var-get platform-active),
        total-practitioners: (var-get total-practitioners),
        total-sessions: (var-get total-sessions),
        total-circles: (var-get total-healing-circles),
        wellness-index: (var-get wellness-index)
    })
)

(define-read-only (is-practitioner-active (practitioner principal))
    (match (map-get? practitioners practitioner)
        practitioner-data (ok (get active practitioner-data))
        (ok false)
    )
)

;; Public functions

;; Register new healing practitioner
(define-public (register-practitioner (name (string-ascii 100)) (specialization (string-ascii 100)) (credentials (string-ascii 200)))
    (let
        (
            (practitioner tx-sender)
        )
        (asserts! (var-get platform-active) err-inactive)
        (asserts! (is-none (map-get? practitioners practitioner)) err-already-exists)
        
        (map-set practitioners practitioner {
            name: name,
            specialization: specialization,
            credentials: credentials,
            active: true,
            session-count: u0,
            rating: u50,
            joined-at: stacks-block-height
        })
        
        (var-set total-practitioners (+ (var-get total-practitioners) u1))
        (ok true)
    )
)

;; Update practitioner status
(define-public (update-practitioner-status (practitioner principal) (active bool))
    (let
        (
            (practitioner-data (unwrap! (map-get? practitioners practitioner) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set practitioners practitioner
            (merge practitioner-data { active: active })
        )
        (ok true)
    )
)

;; Schedule healing session
(define-public (schedule-session (session-type (string-ascii 50)) (participant-count uint) (scheduled-at uint))
    (let
        (
            (session-id (+ (var-get total-sessions) u1))
            (practitioner tx-sender)
            (practitioner-data (unwrap! (map-get? practitioners practitioner) err-not-found))
        )
        (asserts! (get active practitioner-data) err-unauthorized)
        (asserts! (> participant-count u0) err-invalid-input)
        
        (map-set healing-sessions session-id {
            practitioner: practitioner,
            session-type: session-type,
            participant-count: participant-count,
            scheduled-at: scheduled-at,
            completed: false,
            outcome-rating: u0,
            notes: ""
        })
        
        (var-set total-sessions session-id)
        (ok session-id)
    )
)

;; Complete healing session with outcome
(define-public (complete-session (session-id uint) (outcome-rating uint) (notes (string-ascii 500)))
    (let
        (
            (session (unwrap! (map-get? healing-sessions session-id) err-not-found))
            (practitioner (get practitioner session))
            (practitioner-data (unwrap! (map-get? practitioners practitioner) err-not-found))
        )
        (asserts! (is-eq tx-sender practitioner) err-unauthorized)
        (asserts! (not (get completed session)) err-invalid-input)
        (asserts! (<= outcome-rating u100) err-invalid-input)
        
        (map-set healing-sessions session-id
            (merge session {
                completed: true,
                outcome-rating: outcome-rating,
                notes: notes
            })
        )
        
        (map-set practitioners practitioner
            (merge practitioner-data {
                session-count: (+ (get session-count practitioner-data) u1)
            })
        )
        
        (ok true)
    )
)

;; Document traditional healing practice
(define-public (document-practice (practice-name (string-ascii 100)) (origin (string-ascii 100)) (description (string-ascii 500)))
    (let
        (
            (practice-id (+ (var-get total-sessions) u1))
        )
        (asserts! (var-get platform-active) err-inactive)
        
        (map-set traditional-practices practice-id {
            practice-name: practice-name,
            origin: origin,
            description: description,
            documented-by: tx-sender,
            preserved-at: stacks-block-height,
            usage-count: u0
        })
        
        (ok practice-id)
    )
)

;; Create healing circle
(define-public (create-healing-circle (topic (string-ascii 200)) (max-participants uint) (scheduled-date uint))
    (let
        (
            (circle-id (+ (var-get total-healing-circles) u1))
            (practitioner-data (unwrap! (map-get? practitioners tx-sender) err-not-found))
        )
        (asserts! (get active practitioner-data) err-unauthorized)
        (asserts! (> max-participants u0) err-invalid-input)
        
        (map-set healing-circles circle-id {
            facilitator: tx-sender,
            topic: topic,
            max-participants: max-participants,
            current-participants: u0,
            scheduled-date: scheduled-date,
            active: true,
            completed: false
        })
        
        (var-set total-healing-circles circle-id)
        (ok circle-id)
    )
)

;; Join healing circle
(define-public (join-healing-circle (circle-id uint))
    (let
        (
            (circle (unwrap! (map-get? healing-circles circle-id) err-not-found))
            (current-count (get current-participants circle))
        )
        (asserts! (get active circle) err-inactive)
        (asserts! (< current-count (get max-participants circle)) err-capacity-reached)
        
        (map-set healing-circles circle-id
            (merge circle {
                current-participants: (+ current-count u1)
            })
        )
        
        (ok true)
    )
)

;; Update wellness tracking
(define-public (update-wellness (member principal) (wellness-score uint))
    (let
        (
            (current-data (default-to
                { wellness-score: u50, sessions-attended: u0, circles-joined: u0, last-assessment: u0, improvement-trend: 0 }
                (map-get? community-wellness member)
            ))
            (old-score (get wellness-score current-data))
            (trend (- (to-int wellness-score) (to-int old-score)))
        )
        (asserts! (<= wellness-score u100) err-invalid-input)
        
        (map-set community-wellness member
            (merge current-data {
                wellness-score: wellness-score,
                last-assessment: stacks-block-height,
                improvement-trend: trend
            })
        )
        
        (ok true)
    )
)

;; Create trauma recovery program
(define-public (create-trauma-program (program-name (string-ascii 100)) (duration-weeks uint))
    (let
        (
            (program-id (+ (var-get total-healing-circles) u1))
            (practitioner-data (unwrap! (map-get? practitioners tx-sender) err-not-found))
        )
        (asserts! (get active practitioner-data) err-unauthorized)
        
        (map-set trauma-programs program-id {
            program-name: program-name,
            coordinator: tx-sender,
            participants: u0,
            start-date: stacks-block-height,
            duration-weeks: duration-weeks,
            active: true,
            success-rate: u0
        })
        
        (ok program-id)
    )
)

;; Admin: Toggle platform status
(define-public (toggle-platform)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set platform-active (not (var-get platform-active)))
        (ok (var-get platform-active))
    )
)

;; Admin: Update community wellness index
(define-public (update-wellness-index (new-index uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-index u1000) err-invalid-input)
        (var-set wellness-index new-index)
        (ok true)
    )
)

