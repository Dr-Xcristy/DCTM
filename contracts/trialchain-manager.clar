;; trialchain-manager.clar
;; A Clarity smart contract for a Decentralized Clinical Trial Management (DCTM) system.
;; This contract provides a secure and transparent way to manage clinical trials,
;; including trial creation, participant registration, consent management, and
;; logging of trial milestones and data hashes. Sensitive participant data
;; is expected to be managed off-chain, with only verifiable hashes on-chain.

;; --- Constants ---

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u2001))
(define-constant ERR-TRIAL-NOT-FOUND (err u2002))
(define-constant ERR-PARTICIPANT-ALREADY-REGISTERED (err u2003))
(define-constant ERR-PARTICIPANT-NOT-REGISTERED (err u2004))
(define-constant ERR-CONSENT-NOT-FOUND (err u2005))
(define-constant ERR-TRIAL-ALREADY-STARTED (err u2006))
(define-constant ERR-TRIAL-NOT-STARTED (err u2007))
(define-constant ERR-INVALID-TRIAL-ID (err u2008))
(define-constant ERR-INVALID-DATA-HASH (err u2009))
(define-constant ERR-CONSENT-ALREADY-GIVEN (err u2010))
(define-constant ERR-TRIAL-COMPLETED (err u2011))
(define-constant ERR-INVALID-STATUS_CODE (err u2012))
(define-constant ERR-TRIAL-HAS-NO-PRINCIPAL_INVESTIGATOR (err u2013))
(define-constant ERR-TRIAL-HAS-NO-PARTICIPANTS (err u2014))

;; Trial Statuses
(define-constant TRIAL-STATUS-PROPOSED u0)
(define-constant TRIAL-STATUS-ACTIVE u1)
(define-constant TRIAL-STATUS-COMPLETED u2)
(define-constant TRIAL-STATUS-CANCELLED u3)

;; --- Data Maps and Variables ---

;; Map: clinical-trials
;; Stores information about each clinical trial.
;; Key: (trial-id uint)
;; Value: {
;;   principal-investigator: principal, ;; The lead researcher/entity managing the trial
;;   name: (string-ascii 256),         ;; Name of the trial
;;   description-hash: (string-ascii 256), ;; IPFS/Arweave hash of the trial protocol document
;;   start-date: uint,                 ;; Planned start date
;;   end-date: uint,                   ;; Planned end date
;;   status: uint,                     ;; Current status (PROPOSED, ACTIVE, COMPLETED, CANCELLED)
;;   creation-date: uint               ;; Timestamp of trial creation
;; }
(define-map clinical-trials uint {
  principal-investigator: principal,
  name: (string-ascii 256),
  description-hash: (string-ascii 256),
  start-date: uint,
  end-date: uint,
  status: uint,
  creation-date: uint
})

;; Map: trial-id-counter
;; Generates unique IDs for new clinical trials.
;; Value: (uint)
(define-private-variable trial-id-counter uint u0)

;; Map: trial-participants
;; Stores participants registered for each trial.
;; Key: {trial-id: uint, participant-address: principal}
;; Value: {
;;   registration-date: uint,     ;; Timestamp of participant registration
;;   consent-hash: (string-ascii 256), ;; Hash of signed consent form (optional if not yet given)
;;   consent-date: uint,          ;; Timestamp when consent was given (u0 if not given)
;;   participant-external-id: (string-ascii 256) ;; External ID for participant privacy (e.g., pseudonymized ID)
;; }
(define-map trial-participants {trial-id: uint, participant-address: principal} {
  registration-date: uint,
  consent-hash: (string-ascii 256),
  consent-date: uint,
  participant-external-id: (string-ascii 256)
})

;; Map: trial-milestones
;; Logs significant events or data points during a trial.
;; Key: {trial-id: uint, milestone-index: uint}
;; Value: {
;;   description: (string-ascii 256),  ;; Description of the milestone
;;   data-hash: (string-ascii 256),    ;; Hash of relevant data at this milestone
;;   timestamp: uint                   ;; Timestamp of the milestone
;; }
(define-map trial-milestones {trial-id: uint, milestone-index: uint} {
  description: (string-ascii 256),
  data-hash: (string-ascii 256),
  timestamp: uint
})

;; Map: trial-milestone-counter
;; Counts milestones per trial for unique indexing.
;; Key: (trial-id uint)
;; Value: (uint)
(define-map trial-milestone-counter uint uint)

;; --- Private Helper Functions ---

(define-private fun is-principal-investigator (trial-id uint)
  (is-eq tx-sender (get principal-investigator (unwrap! (map-get? clinical-trials trial-id) ERR-TRIAL-NOT-FOUND)))
)

;; --- Public Functions ---

;; @desc Creates a new clinical trial entry. Only the creator is set as the principal investigator.
;; @param name (string-ascii 256) - The name of the clinical trial.
;; @param description-hash (string-ascii 256) - IPFS/Arweave hash of the detailed trial protocol.
;; @param start-date uint - Proposed start date (timestamp).
;; @param end-date uint - Proposed end date (timestamp).
;; @param current-timestamp uint - Current timestamp, provided by the calling dApp.
;; @returns (response uint uint) - OK with the new trial ID, or an error.
(define-public fun create-trial (
  name (string-ascii 256),
  description-hash (string-ascii 256),
  start-date uint,
  end-date uint,
  current-timestamp uint
))
  (begin
    (asserts! (not (is-eq name "")) ERR-INVALID-TRIAL-ID)
    (asserts! (not (is-eq description-hash "")) ERR-INVALID-DATA-HASH)
    (asserts! (> end-date start-date) ERR-INVALID-TRIAL-ID)
    (asserts! (> start-date current-timestamp) ERR-INVALID-TRIAL-ID) ;; Start date must be in the future

    (var-set trial-id-counter (+ (var-get trial-id-counter) u1))
    (let ((new-trial-id (var-get trial-id-counter)))
      (map-set clinical-trials new-trial-id {
        principal-investigator: tx-sender,
        name: name,
        description-hash: description-hash,
        start-date: start-date,
        end-date: end-date,
        status: TRIAL-STATUS-PROPOSED,
        creation-date: current-timestamp
      })
      (map-set trial-milestone-counter new-trial-id u0) ;; Initialize milestone counter
      (ok new-trial-id)
    )
  )
)

;; @desc Updates the status of a clinical trial. Only the principal investigator can update.
;; @param trial-id uint - The ID of the trial to update.
;; @param new-status uint - The new status code (e.g., TRIAL-STATUS-ACTIVE).
;; @param current-timestamp uint - Current timestamp.
;; @returns (response bool uint) - OK true if updated, or an error.
(define-public fun update-trial-status (trial-id uint) (new-status uint) (current-timestamp uint))
  (let
    ((trial-info (unwrap! (map-get? clinical-trials trial-id) ERR-TRIAL-NOT-FOUND)))
    (asserts! (is-principal-investigator trial-id) ERR-NOT-AUTHORIZED)
    (asserts! (or
                (is-eq new-status TRIAL-STATUS-PROPOSED)
                (is-eq new-status TRIAL-STATUS-ACTIVE)
                (is-eq new-status TRIAL-STATUS-COMPLETED)
                (is-eq new-status TRIAL-STATUS-CANCELLED))
              ERR-INVALID-STATUS_CODE)
    (asserts! (not (is-eq (get status trial-info) TRIAL-STATUS-COMPLETED)) ERR-TRIAL-COMPLETED) ;; Cannot change status after completion

    (map-set clinical-trials trial-id (merge trial-info {
      status: new-status
    }))

    ;; Log status change as a milestone
    (try! (log-trial-milestone trial-id "Trial status updated" (print (concat "Status changed to: " (repr new-status))) current-timestamp))

    (ok true)
  )
)

;; @desc Registers a participant for a clinical trial.
;; @param trial-id uint - The ID of the trial.
;; @param participant-address principal - The address of the participant.
;; @param participant-external-id (string-ascii 256) - A pseudonymized ID for the participant for privacy.
;; @param current-timestamp uint - Current timestamp.
;; @returns (response bool uint) - OK true if registered, or an error.
(define-public fun register-participant (trial-id uint) (participant-address principal) (participant-external-id (string-ascii 256)) (current-timestamp uint))
  (begin
    (asserts! (is-principal-investigator trial-id) ERR-NOT-AUTHORIZED)
    (asserts! (map-contains? clinical-trials trial-id) ERR-TRIAL-NOT-FOUND)
    (asserts! (not (is-eq (get status (unwrap! (map-get? clinical-trials trial-id) ERR-TRIAL-NOT-FOUND)) TRIAL-STATUS-COMPLETED)) ERR-TRIAL-COMPLETED)
    (asserts! (not (map-contains? trial-participants {trial-id: trial-id, participant-address: participant-address})) ERR-PARTICIPANT-ALREADY-REGISTERED)
    (asserts! (not (is-eq participant-external-id "")) ERR-INVALID-DATA-HASH)

    (map-set trial-participants {trial-id: trial-id, participant-address: participant-address} {
      registration-date: current-timestamp,
      consent-hash: "", ;; No consent yet
      consent-date: u0,
      participant-external-id: participant-external-id
    })
    (ok true)
  )
)

;; @desc Records the consent for a registered participant. Can only be done by the participant.
;; @param trial-id uint - The ID of the trial.
;; @param consent-hash (string-ascii 256) - Hash of the signed consent form.
;; @param current-timestamp uint - Current timestamp.
;; @returns (response bool uint) - OK true if consent recorded, or an error.
(define-public fun record-participant-consent (trial-id uint) (consent-hash (string-ascii 256)) (current-timestamp uint))
  (let
    ((participant-entry (unwrap! (map-get? trial-participants {trial-id: trial-id, participant-address: tx-sender}) ERR-PARTICIPANT-NOT-REGISTERED)))
    (asserts! (not (is-eq consent-hash "")) ERR-INVALID-DATA-HASH)
    (asserts! (is-eq (get consent-date participant-entry) u0) ERR-CONSENT-ALREADY-GIVEN) ;; Ensure consent is not given twice

    (map-set trial-participants {trial-id: trial-id, participant-address: tx-sender} (merge participant-entry {
      consent-hash: consent-hash,
      consent-date: current-timestamp
    }))
    (ok true)
  )
)

;; @desc Logs a significant milestone or data point for a trial. Only the principal investigator can log.
;; @param trial-id uint - The ID of the trial.
;; @param description (string-ascii 256) - A brief description of the milestone.
;; @param data-hash (string-ascii 256) - Hash of associated trial data (e.g., summary of results, raw data hash).
;; @param current-timestamp uint - Current timestamp.
;; @returns (response uint uint) - OK with the milestone index, or an error.
(define-public fun log-trial-milestone (
  trial-id uint,
  description (string-ascii 256),
  data-hash (string-ascii 256),
  current-timestamp uint
))
  (let
    ((current-trial-info (unwrap! (map-get? clinical-trials trial-id) ERR-TRIAL-NOT-FOUND)))
    (asserts! (is-principal-investigator trial-id) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get status current-trial-info) TRIAL-STATUS-PROPOSED)) ERR-TRIAL-NOT-STARTED)
    (asserts! (not (is-eq (get status current-trial-info) TRIAL-STATUS-COMPLETED)) ERR-TRIAL-COMPLETED)
    (asserts! (not (is-eq (get status current-trial-info) TRIAL-STATUS-CANCELLED)) ERR-TRIAL-COMPLETED)
    (asserts! (not (is-eq description "")) ERR-INVALID-DATA-HASH)
    (asserts! (not (is-eq data-hash "")) ERR-INVALID-DATA-HASH)

    (let ((milestone-idx (var-get (map-get? trial-milestone-counter trial-id))))
      (map-set trial-milestone-counter trial-id (+ milestone-idx u1))
      (map-set trial-milestones {trial-id: trial-id, milestone-index: milestone-idx} {
        description: description,
        data-hash: data-hash,
        timestamp: current-timestamp
      })
      (ok milestone-idx)
    )
  )
)

;; --- Read-Only Functions ---

;; @desc Retrieves information about a specific clinical trial.
;; @param trial-id uint - The ID of the trial.
;; @returns (response (tuple (principal-investigator principal) (name (string-ascii 256)) (description-hash (string-ascii 256)) (start-date uint) (end-date uint) (status uint) (creation-date uint)) uint)
(define-read-only fun get-trial-info (trial-id uint)
  (ok (unwrap! (map-get? clinical-trials trial-id) ERR-TRIAL-NOT-FOUND))
)

;; @desc Retrieves information about a participant in a specific trial.
;; @param trial-id uint - The ID of the trial.
;; @param participant-address principal - The address of the participant.
;; @returns (response (tuple (registration-date uint) (consent-hash (string-ascii 256)) (consent-date uint) (participant-external-id (string-ascii 256))) uint)
(define-read-only fun get-participant-info (trial-id uint) (participant-address principal)
  (ok (unwrap! (map-get? trial-participants {trial-id: trial-id, participant-address: participant-address}) ERR-PARTICIPANT-NOT-REGISTERED))
)

;; @desc Retrieves a specific trial milestone.
;; @param trial-id uint - The ID of the trial.
;; @param milestone-index uint - The index of the milestone.
;; @returns (response (tuple (description (string-ascii 256)) (data-hash (string-ascii 256)) (timestamp uint)) uint)
(define-read-only fun get-trial-milestone (trial-id uint) (milestone-index uint)
  (ok (unwrap! (map-get? trial-milestones {trial-id: trial-id, milestone-index: milestone-index}) ERR-TRIAL-NOT-FOUND))
)

;; @desc Retrieves the total number of milestones recorded for a trial.
;; @param trial-id uint - The ID of the trial.
;; @returns (response uint uint)
(define-read-only fun get-milestone-count (trial-id uint)
  (ok (default-to u0 (map-get? trial-milestone-counter trial-id)))
)

;; @desc Retrieves the current trial ID counter.
;; @returns (response uint uint)
(define-read-only fun get-trial-id-counter ())
  (ok (var-get trial-id-counter))
)