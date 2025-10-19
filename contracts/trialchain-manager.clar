;; TrialChain Manager - Clinical Trial Management Smart Contract
;; Version: 1.0.0
;; Description: Manages clinical trials, participants, and data records on the blockchain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-invalid-date (err u105))

;; Data Variables
(define-data-var trial-nonce uint u0)
(define-data-var participant-nonce uint u0)
(define-data-var data-record-nonce uint u0)

;; Data Maps
(define-map trials
  uint
  {
    name: (string-ascii 256),
    description-hash: (string-ascii 256),
    sponsor: principal,
    start-date: uint,
    end-date: uint,
    status: (string-ascii 20),
    participant-count: uint,
    created-at: uint
  }
)

(define-map participants
  uint
  {
    trial-id: uint,
    participant-address: principal,
    consent-hash: (string-ascii 256),
    enrolled-at: uint,
    status: (string-ascii 20)
  }
)

(define-map data-records
  uint
  {
    trial-id: uint,
    participant-id: uint,
    data-hash: (string-ascii 256),
    description: (string-ascii 256),
    recorded-by: principal,
    recorded-at: uint,
    verified: bool
  }
)

;; Authorization Maps
(define-map trial-researchers
  { trial-id: uint, researcher: principal }
  bool
)

(define-map trial-sponsors
  { trial-id: uint }
  principal
)

;; Read-only functions
(define-read-only (get-trial (trial-id uint))
  (map-get? trials trial-id)
)

(define-read-only (get-participant (participant-id uint))
  (map-get? participants participant-id)
)

(define-read-only (get-data-record (record-id uint))
  (map-get? data-records record-id)
)

(define-read-only (get-trial-nonce)
  (var-get trial-nonce)
)

(define-read-only (get-participant-nonce)
  (var-get participant-nonce)
)

(define-read-only (get-data-record-nonce)
  (var-get data-record-nonce)
)

(define-read-only (is-trial-researcher (trial-id uint) (researcher principal))
  (default-to false (map-get? trial-researchers { trial-id: trial-id, researcher: researcher }))
)

(define-read-only (get-trial-sponsor (trial-id uint))
  (map-get? trial-sponsors { trial-id: trial-id })
)

;; Private functions
(define-private (is-authorized-for-trial (trial-id uint) (caller principal))
  (let
    (
      (trial (unwrap! (get-trial trial-id) false))
      (sponsor (get sponsor trial))
    )
    (or
      (is-eq caller sponsor)
      (is-eq caller contract-owner)
      (is-trial-researcher trial-id caller)
    )
  )
)

;; Public functions

;; Create a new clinical trial
(define-public (create-trial 
  (name (string-ascii 256))
  (description-hash (string-ascii 256))
  (start-date uint)
  (end-date uint)
)
  (let
    (
      (new-trial-id (+ (var-get trial-nonce) u1))
    )
    ;; Validate dates
    (asserts! (< start-date end-date) err-invalid-date)

    ;; Create trial
    (map-set trials new-trial-id
      {
        name: name,
        description-hash: description-hash,
        sponsor: tx-sender,
        start-date: start-date,
        end-date: end-date,
        status: "pending",
        participant-count: u0,
        created-at: block-height
      }
    )

    ;; Set sponsor mapping
    (map-set trial-sponsors { trial-id: new-trial-id } tx-sender)

    ;; Increment nonce
    (var-set trial-nonce new-trial-id)

    (ok new-trial-id)
  )
)

;; Update trial status
(define-public (update-trial-status (trial-id uint) (new-status (string-ascii 20)))
  (let
    (
      (trial (unwrap! (get-trial trial-id) err-not-found))
    )
    ;; Check authorization
    (asserts! (is-authorized-for-trial trial-id tx-sender) err-unauthorized)

    ;; Update trial
    (map-set trials trial-id
      (merge trial { status: new-status })
    )

    (ok true)
  )
)

;; Add researcher to trial
(define-public (add-researcher (trial-id uint) (researcher principal))
  (let
    (
      (trial (unwrap! (get-trial trial-id) err-not-found))
      (sponsor (get sponsor trial))
    )
    ;; Only sponsor or owner can add researchers
    (asserts! (or (is-eq tx-sender sponsor) (is-eq tx-sender contract-owner)) err-unauthorized)

    ;; Add researcher
    (map-set trial-researchers { trial-id: trial-id, researcher: researcher } true)

    (ok true)
  )
)

;; Enroll participant in trial
(define-public (enroll-participant 
  (trial-id uint)
  (participant-address principal)
  (consent-hash (string-ascii 256))
)
  (let
    (
      (trial (unwrap! (get-trial trial-id) err-not-found))
      (new-participant-id (+ (var-get participant-nonce) u1))
    )
    ;; Check authorization
    (asserts! (is-authorized-for-trial trial-id tx-sender) err-unauthorized)

    ;; Create participant record
    (map-set participants new-participant-id
      {
        trial-id: trial-id,
        participant-address: participant-address,
        consent-hash: consent-hash,
        enrolled-at: block-height,
        status: "active"
      }
    )

    ;; Update trial participant count
    (map-set trials trial-id
      (merge trial { participant-count: (+ (get participant-count trial) u1) })
    )

    ;; Increment nonce
    (var-set participant-nonce new-participant-id)

    (ok new-participant-id)
  )
)

;; Record data for participant
(define-public (record-data 
  (trial-id uint)
  (participant-id uint)
  (description (string-ascii 256))
  (data-hash (string-ascii 256))
)
  (let
    (
      (trial (unwrap! (get-trial trial-id) err-not-found))
      (participant (unwrap! (get-participant participant-id) err-not-found))
      (new-record-id (+ (var-get data-record-nonce) u1))
    )
    ;; Check authorization
    (asserts! (is-authorized-for-trial trial-id tx-sender) err-unauthorized)

    ;; Verify participant belongs to trial
    (asserts! (is-eq (get trial-id participant) trial-id) err-unauthorized)

    ;; Create data record
    (map-set data-records new-record-id
      {
        trial-id: trial-id,
        participant-id: participant-id,
        data-hash: data-hash,
        description: description,
        recorded-by: tx-sender,
        recorded-at: block-height,
        verified: false
      }
    )

    ;; Increment nonce
    (var-set data-record-nonce new-record-id)

    (ok new-record-id)
  )
)

;; Verify data record
(define-public (verify-data-record (record-id uint))
  (let
    (
      (record (unwrap! (get-data-record record-id) err-not-found))
      (trial-id (get trial-id record))
    )
    ;; Check authorization
    (asserts! (is-authorized-for-trial trial-id tx-sender) err-unauthorized)

    ;; Update record
    (map-set data-records record-id
      (merge record { verified: true })
    )

    (ok true)
  )
)

;; Update participant status
(define-public (update-participant-status 
  (participant-id uint)
  (new-status (string-ascii 20))
)
  (let
    (
      (participant (unwrap! (get-participant participant-id) err-not-found))
      (trial-id (get trial-id participant))
    )
    ;; Check authorization
    (asserts! (is-authorized-for-trial trial-id tx-sender) err-unauthorized)

    ;; Update participant
    (map-set participants participant-id
      (merge participant { status: new-status })
    )

    (ok true)
  )
)

;; Remove researcher from trial
(define-public (remove-researcher (trial-id uint) (researcher principal))
  (let
    (
      (trial (unwrap! (get-trial trial-id) err-not-found))
      (sponsor (get sponsor trial))
    )
    ;; Only sponsor or owner can remove researchers
    (asserts! (or (is-eq tx-sender sponsor) (is-eq tx-sender contract-owner)) err-unauthorized)

    ;; Remove researcher
    (map-delete trial-researchers { trial-id: trial-id, researcher: researcher })

    (ok true)
  )
)