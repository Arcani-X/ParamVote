;; title: ParamVote
;; version: 1.0.0
;; summary: Specialized governance contract for DeFi protocol configuration
;; description: Enables on-chain voting for protocol parameters, fee adjustments, and oracle updates

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-proposal-expired (err u103))
(define-constant err-proposal-active (err u104))
(define-constant err-insufficient-votes (err u105))
(define-constant err-already-executed (err u106))
(define-constant err-invalid-parameter (err u107))
(define-constant err-unauthorized (err u108))

;; Proposal types
(define-constant proposal-type-fee u1)
(define-constant proposal-type-oracle u2)
(define-constant proposal-type-config u3)

;; Voting parameters
(define-constant voting-period u1440) ;; ~10 days in blocks (assuming 10 min blocks)
(define-constant quorum-percentage u20) ;; 20% quorum required
(define-constant approval-threshold u51) ;; 51% approval required

;; Data Variables
(define-data-var proposal-count uint u0)
(define-data-var total-voting-power uint u0)
(define-data-var protocol-fee-rate uint u100) ;; in basis points (1% = 100)
(define-data-var oracle-address principal contract-owner)
(define-data-var oracle-update-delay uint u144) ;; ~1 day in blocks
(define-data-var min-proposal-deposit uint u1000000) ;; 1 STX in microSTX

;; Data Maps
(define-map proposals
    uint
    {
        proposer: principal,
        proposal-type: uint,
        parameter-name: (string-ascii 64),
        current-value: uint,
        proposed-value: uint,
        description: (string-utf8 256),
        start-block: uint,
        end-block: uint,
        votes-for: uint,
        votes-against: uint,
        executed: bool,
        passed: bool
    }
)

(define-map votes
    { proposal-id: uint, voter: principal }
    { vote: bool, voting-power: uint }
)

(define-map voter-power
    principal
    uint
)

(define-map protocol-parameters
    (string-ascii 64)
    { value: uint, last-updated: uint, updatable: bool }
)

;; Initialize protocol parameters
(map-set protocol-parameters "protocol-fee"
    { value: u100, last-updated: u0, updatable: true })
(map-set protocol-parameters "withdrawal-fee"
    { value: u50, last-updated: u0, updatable: true })
(map-set protocol-parameters "deposit-limit"
    { value: u1000000000, last-updated: u0, updatable: true })
(map-set protocol-parameters "oracle-heartbeat"
    { value: u144, last-updated: u0, updatable: true })

;; Public Functions

;; Register voting power for governance participants
(define-public (register-voter (voting-power uint))
    (begin
        (asserts! (> voting-power u0) err-invalid-parameter)
        (map-set voter-power tx-sender voting-power)
        (var-set total-voting-power (+ (var-get total-voting-power) voting-power))
        (ok true)
    )
)

;; Update voting power (only by contract owner for simplicity)
(define-public (update-voting-power (voter principal) (new-power uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (let
            (
                (old-power (default-to u0 (map-get? voter-power voter)))
            )
            (map-set voter-power voter new-power)
            (var-set total-voting-power
                (+ (- (var-get total-voting-power) old-power) new-power))
            (ok true)
        )
    )
)

;; Create a new proposal
(define-public (create-proposal
    (proposal-type uint)
    (parameter-name (string-ascii 64))
    (proposed-value uint)
    (description (string-utf8 256)))
    (let
        (
            (proposal-id (+ (var-get proposal-count) u1))
            (current-param (unwrap! (map-get? protocol-parameters parameter-name) err-not-found))
            (voter-power-amount (default-to u0 (map-get? voter-power tx-sender)))
        )
        ;; Verify proposer has voting power
        (asserts! (> voter-power-amount u0) err-unauthorized)

        ;; Verify parameter is updatable
        (asserts! (get updatable current-param) err-invalid-parameter)

        ;; Verify proposal type is valid
        (asserts! (or (is-eq proposal-type proposal-type-fee)
                     (or (is-eq proposal-type proposal-type-oracle)
                         (is-eq proposal-type proposal-type-config)))
                  err-invalid-parameter)

        ;; Create the proposal
        (map-set proposals proposal-id
            {
                proposer: tx-sender,
                proposal-type: proposal-type,
                parameter-name: parameter-name,
                current-value: (get value current-param),
                proposed-value: proposed-value,
                description: description,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height voting-period),
                votes-for: u0,
                votes-against: u0,
                executed: false,
                passed: false
            }
        )

        (var-set proposal-count proposal-id)
        (ok proposal-id)
    )
)

;; Cast a vote on a proposal
(define-public (cast-vote (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
            (voter-power-amount (unwrap! (map-get? voter-power tx-sender) err-unauthorized))
            (existing-vote (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
        )
        ;; Check if already voted
        (asserts! (is-none existing-vote) err-already-voted)

        ;; Check if proposal is still active
        (asserts! (< stacks-block-height (get end-block proposal)) err-proposal-expired)
        (asserts! (>= stacks-block-height (get start-block proposal)) err-proposal-active)

        ;; Record the vote
        (map-set votes
            { proposal-id: proposal-id, voter: tx-sender }
            { vote: vote-for, voting-power: voter-power-amount }
        )

        ;; Update proposal vote counts
        (map-set proposals proposal-id
            (merge proposal
                (if vote-for
                    { votes-for: (+ (get votes-for proposal) voter-power-amount), votes-against: (get votes-against proposal) }
                    { votes-for: (get votes-for proposal), votes-against: (+ (get votes-against proposal) voter-power-amount) }
                )
            )
        )

        (ok true)
    )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
            (total-power (var-get total-voting-power))
        )
        ;; Check if proposal has ended
        (asserts! (>= stacks-block-height (get end-block proposal)) err-proposal-active)

        ;; Check if not already executed
        (asserts! (not (get executed proposal)) err-already-executed)

        ;; Check quorum (20% of total voting power must participate)
        (asserts! (>= (* total-votes u100) (* total-power quorum-percentage))
                  err-insufficient-votes)

        ;; Check if proposal passed (51% of votes must be in favor)
        (let
            (
                (passed (>= (* (get votes-for proposal) u100)
                           (* total-votes approval-threshold)))
            )
            ;; Update proposal status
            (map-set proposals proposal-id
                (merge proposal { executed: true, passed: passed })
            )

            ;; If passed, update the parameter
            (if passed
                (begin
                    (map-set protocol-parameters (get parameter-name proposal)
                        {
                            value: (get proposed-value proposal),
                            last-updated: stacks-block-height,
                            updatable: true
                        }
                    )

                    ;; Update specific state variables based on parameter
                    (if (is-eq (get parameter-name proposal) "protocol-fee")
                        (var-set protocol-fee-rate (get proposed-value proposal))
                        true
                    )

                    (if (is-eq (get parameter-name proposal) "oracle-heartbeat")
                        (var-set oracle-update-delay (get proposed-value proposal))
                        true
                    )

                    (ok { success: true, passed: true })
                )
                (ok { success: true, passed: false })
            )
        )
    )
)

;; Update oracle address (requires governance vote or owner)
(define-public (update-oracle-address (new-oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set oracle-address new-oracle)
        (ok true)
    )
)

;; Read-Only Functions

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get voter power
(define-read-only (get-voter-power (voter principal))
    (default-to u0 (map-get? voter-power voter))
)

;; Get protocol parameter
(define-read-only (get-parameter (param-name (string-ascii 64)))
    (map-get? protocol-parameters param-name)
)

;; Get current protocol fee rate
(define-read-only (get-protocol-fee-rate)
    (ok (var-get protocol-fee-rate))
)

;; Get oracle address
(define-read-only (get-oracle-address)
    (ok (var-get oracle-address))
)

;; Get total voting power
(define-read-only (get-total-voting-power)
    (ok (var-get total-voting-power))
)

;; Get proposal count
(define-read-only (get-proposal-count)
    (ok (var-get proposal-count))
)

;; Check if proposal has reached quorum
(define-read-only (check-quorum (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let
            (
                (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
                (total-power (var-get total-voting-power))
            )
            (ok (>= (* total-votes u100) (* total-power quorum-percentage)))
        )
        err-not-found
    )
)

;; Check if proposal is passing
(define-read-only (is-proposal-passing (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let
            (
                (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
            )
            (if (> total-votes u0)
                (ok (>= (* (get votes-for proposal) u100)
                       (* total-votes approval-threshold)))
                (ok false)
            )
        )
        err-not-found
    )
)

;; Get proposal status
(define-read-only (get-proposal-status (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (ok {
            active: (and (>= stacks-block-height (get start-block proposal))
                        (< stacks-block-height (get end-block proposal))),
            executed: (get executed proposal),
            passed: (get passed proposal),
            votes-for: (get votes-for proposal),
            votes-against: (get votes-against proposal)
        })
        err-not-found
    )
)
