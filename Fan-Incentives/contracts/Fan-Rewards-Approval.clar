;; Artist Fan Engagement Rewards System Smart Contract
;; A blockchain-based platform enabling artists to create incentivized campaigns
;; where fans earn STX tokens for completing verified engagement activities such as
;; social media interactions, streaming milestones, and event participation

;; Error constants for access control and validation
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-ARTIST-NOT-FOUND (err u101))
(define-constant ERR-CAMPAIGN-NOT-FOUND (err u102))
(define-constant ERR-CAMPAIGN-EXPIRED (err u103))
(define-constant ERR-CAMPAIGN-INACTIVE (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-ALREADY-CLAIMED (err u106))
(define-constant ERR-INVALID-ENGAGEMENT (err u107))
(define-constant ERR-INVALID-AMOUNT (err u108))
(define-constant ERR-CAMPAIGN-EXISTS (err u109))
(define-constant ERR-INVALID-DURATION (err u110))
(define-constant ERR-FAN-NOT-FOUND (err u111))
(define-constant ERR-PROFILE-EXISTS (err u112))
(define-constant ERR-VERIFICATION-FAILED (err u113))
(define-constant ERR-INVALID-INPUT (err u114))

;; Campaign and reward configuration constants
(define-constant max-campaign-duration u8760)
(define-constant min-campaign-duration u24)
(define-constant max-reward-amount u1000000)
(define-constant min-reward-amount u1)
(define-constant max-campaign-id u1000000)
(define-constant max-submissions u1000)

;; Platform administrator principal
(define-constant admin-address tx-sender)

;; Artist account information storage
(define-map artists
    { wallet: principal }
    {
        name: (string-ascii 64),
        genre: (string-ascii 32),
        verified: bool,
        total-campaigns: uint,
        total-rewards-distributed: uint,
        registration-block: uint
    }
)

;; Fan account information storage
(define-map fans
    { wallet: principal }
    {
        handle: (string-ascii 32),
        completed-activities: uint,
        earned-tokens: uint,
        registration-block: uint,
        reputation-score: uint
    }
)

;; Campaign configuration and state storage
(define-map campaigns
    { id: uint }
    {
        artist: principal,
        title: (string-ascii 128),
        description: (string-ascii 256),
        activity-type: (string-ascii 32),
        reward-per-activity: uint,
        total-budget: uint,
        remaining-budget: uint,
        start-block: uint,
        end-block: uint,
        active: bool,
        max-participations: uint,
        manual-verification: bool
    }
)

;; Fan participation tracking for each campaign
(define-map participations
    { fan: principal, campaign: uint }
    {
        submission-count: uint,
        rewards-earned: uint,
        last-submission-block: uint,
        verified: bool
    }
)

;; Activity proof storage for manual verification workflows
(define-map activity-proofs
    { fan: principal, campaign: uint, submission-index: uint }
    {
        proof-hash: (buff 32),
        approved: bool,
        verification-block: uint
    }
)

;; Platform state variables
(define-data-var campaign-counter uint u1)
(define-data-var artist-count uint u0)
(define-data-var fan-count uint u0)
(define-data-var commission-percentage uint u5)
(define-data-var platform-revenue uint u0)

;; Validate campaign ID is within acceptable bounds
(define-private (valid-campaign-id (id uint))
    (and (> id u0) (<= id max-campaign-id))
)

;; Validate submission index is within acceptable bounds
(define-private (valid-submission-index (index uint))
    (and (>= index u0) (< index max-submissions))
)

;; Validate principal is not the zero address
(define-private (valid-principal (address principal))
    (not (is-eq address 'ST000000000000000000002AMW42H))
)

;; Validate proof hash is not empty
(define-private (valid-proof-hash (hash (buff 32)))
    (> (len hash) u0)
)

;; Register a new artist account on the platform
(define-public (register-artist (artist-name (string-ascii 64)) (artist-genre (string-ascii 32)))
    (let
        (
            (existing (map-get? artists { wallet: tx-sender }))
        )
        (asserts! (is-none existing) ERR-PROFILE-EXISTS)
        (asserts! (> (len artist-name) u0) ERR-INVALID-AMOUNT)
        (asserts! (> (len artist-genre) u0) ERR-INVALID-AMOUNT)
        
        (map-set artists
            { wallet: tx-sender }
            {
                name: artist-name,
                genre: artist-genre,
                verified: false,
                total-campaigns: u0,
                total-rewards-distributed: u0,
                registration-block: block-height
            }
        )
        (var-set artist-count (+ (var-get artist-count) u1))
        (ok true)
    )
)

;; Register a new fan account on the platform
(define-public (register-fan (fan-handle (string-ascii 32)))
    (let
        (
            (existing (map-get? fans { wallet: tx-sender }))
        )
        (asserts! (is-none existing) ERR-PROFILE-EXISTS)
        (asserts! (> (len fan-handle) u0) ERR-INVALID-AMOUNT)
        
        (map-set fans
            { wallet: tx-sender }
            {
                handle: fan-handle,
                completed-activities: u0,
                earned-tokens: u0,
                registration-block: block-height,
                reputation-score: u100
            }
        )
        (var-set fan-count (+ (var-get fan-count) u1))
        (ok true)
    )
)

;; Create and fund a new engagement campaign
(define-public (create-campaign 
    (campaign-title (string-ascii 128))
    (campaign-description (string-ascii 256))
    (engagement-type (string-ascii 32))
    (reward-amount uint)
    (duration-blocks uint)
    (max-participations uint)
    (requires-verification bool)
)
    (let
        (
            (campaign-id (var-get campaign-counter))
            (artist-data (unwrap! (map-get? artists { wallet: tx-sender }) ERR-ARTIST-NOT-FOUND))
            (budget-required (* reward-amount max-participations))
            (platform-fee (/ (* budget-required (var-get commission-percentage)) u100))
            (total-payment (+ budget-required platform-fee))
        )
        
        (asserts! (> (len campaign-title) u0) ERR-INVALID-AMOUNT)
        (asserts! (> (len campaign-description) u0) ERR-INVALID-AMOUNT)
        (asserts! (> (len engagement-type) u0) ERR-INVALID-ENGAGEMENT)
        (asserts! (and (>= reward-amount min-reward-amount) 
                      (<= reward-amount max-reward-amount)) ERR-INVALID-AMOUNT)
        (asserts! (and (>= duration-blocks min-campaign-duration) 
                      (<= duration-blocks max-campaign-duration)) ERR-INVALID-DURATION)
        (asserts! (> max-participations u0) ERR-INVALID-AMOUNT)
        (asserts! (<= campaign-id max-campaign-id) ERR-INVALID-INPUT)
        
        (try! (stx-transfer? total-payment tx-sender (as-contract tx-sender)))
        
        (map-set campaigns
            { id: campaign-id }
            {
                artist: tx-sender,
                title: campaign-title,
                description: campaign-description,
                activity-type: engagement-type,
                reward-per-activity: reward-amount,
                total-budget: budget-required,
                remaining-budget: budget-required,
                start-block: block-height,
                end-block: (+ block-height duration-blocks),
                active: true,
                max-participations: max-participations,
                manual-verification: requires-verification
            }
        )
        
        (map-set artists
            { wallet: tx-sender }
            (merge artist-data { total-campaigns: (+ (get total-campaigns artist-data) u1) })
        )
        
        (var-set platform-revenue (+ (var-get platform-revenue) platform-fee))
        (var-set campaign-counter (+ campaign-id u1))
        
        (ok campaign-id)
    )
)

;; Submit an engagement activity for campaign rewards
(define-public (submit-activity (campaign-id uint) (proof-hash (buff 32)))
    (let
        (
            (validated-id (begin 
                (asserts! (valid-campaign-id campaign-id) ERR-INVALID-INPUT)
                campaign-id))
            (validated-proof (begin 
                (asserts! (valid-proof-hash proof-hash) ERR-INVALID-INPUT)
                proof-hash))
            (campaign-data (unwrap! (map-get? campaigns { id: validated-id }) ERR-CAMPAIGN-NOT-FOUND))
            (fan-data (unwrap! (map-get? fans { wallet: tx-sender }) ERR-FAN-NOT-FOUND))
            (participation (default-to 
                { submission-count: u0, rewards-earned: u0, last-submission-block: u0, verified: false }
                (map-get? participations { fan: tx-sender, campaign: validated-id })))
        )
        
        (asserts! (get active campaign-data) ERR-CAMPAIGN-INACTIVE)
        (asserts! (< block-height (get end-block campaign-data)) ERR-CAMPAIGN-EXPIRED)
        (asserts! (< (get submission-count participation) (get max-participations campaign-data)) ERR-ALREADY-CLAIMED)
        (asserts! (>= (get remaining-budget campaign-data) (get reward-per-activity campaign-data)) ERR-INSUFFICIENT-FUNDS)
        (asserts! (valid-submission-index (get submission-count participation)) ERR-INVALID-INPUT)
        
        (if (get manual-verification campaign-data)
            (begin
                (map-set activity-proofs
                    { fan: tx-sender, campaign: validated-id, submission-index: (get submission-count participation) }
                    {
                        proof-hash: validated-proof,
                        approved: false,
                        verification-block: block-height
                    }
                )
                (map-set participations
                    { fan: tx-sender, campaign: validated-id }
                    (merge participation 
                        { 
                            submission-count: (+ (get submission-count participation) u1),
                            last-submission-block: block-height
                        })
                )
                (ok "pending-verification")
            )
            (begin
                (try! (process-reward validated-id campaign-data participation fan-data))
                (ok "reward-distributed")
            )
        )
    )
)

;; Approve a fan's submitted activity and distribute reward
(define-public (approve-activity (fan-wallet principal) (campaign-id uint) (submission-index uint))
    (let
        (
            (validated-fan (begin 
                (asserts! (valid-principal fan-wallet) ERR-INVALID-INPUT)
                fan-wallet))
            (validated-id (begin 
                (asserts! (valid-campaign-id campaign-id) ERR-INVALID-INPUT)
                campaign-id))
            (validated-index (begin 
                (asserts! (valid-submission-index submission-index) ERR-INVALID-INPUT)
                submission-index))
            (campaign-data (unwrap! (map-get? campaigns { id: validated-id }) ERR-CAMPAIGN-NOT-FOUND))
            (proof-data (unwrap! (map-get? activity-proofs 
                { fan: validated-fan, campaign: validated-id, submission-index: validated-index }) ERR-VERIFICATION-FAILED))
            (fan-data (unwrap! (map-get? fans { wallet: validated-fan }) ERR-FAN-NOT-FOUND))
            (participation (unwrap! (map-get? participations { fan: validated-fan, campaign: validated-id }) ERR-VERIFICATION-FAILED))
        )
        
        (asserts! (is-eq tx-sender (get artist campaign-data)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (not (get approved proof-data)) ERR-ALREADY-CLAIMED)
        
        (map-set activity-proofs
            { fan: validated-fan, campaign: validated-id, submission-index: validated-index }
            (merge proof-data { approved: true, verification-block: block-height })
        )
        
        (try! (distribute-reward validated-id campaign-data participation fan-data validated-fan))
        (ok true)
    )
)

;; Process and distribute reward for the current transaction sender
(define-private (process-reward 
    (campaign-id uint)
    (campaign-data { artist: principal, title: (string-ascii 128), description: (string-ascii 256), 
               activity-type: (string-ascii 32), reward-per-activity: uint, total-budget: uint,
               remaining-budget: uint, start-block: uint, end-block: uint, active: bool,
               max-participations: uint, manual-verification: bool })
    (participation { submission-count: uint, rewards-earned: uint, last-submission-block: uint, verified: bool })
    (fan-data { handle: (string-ascii 32), completed-activities: uint, earned-tokens: uint, 
               registration-block: uint, reputation-score: uint })
)
    (distribute-reward campaign-id campaign-data participation fan-data tx-sender)
)

;; Distribute reward tokens to a specified fan
(define-private (distribute-reward
    (campaign-id uint)
    (campaign-data { artist: principal, title: (string-ascii 128), description: (string-ascii 256), 
               activity-type: (string-ascii 32), reward-per-activity: uint, total-budget: uint,
               remaining-budget: uint, start-block: uint, end-block: uint, active: bool,
               max-participations: uint, manual-verification: bool })
    (participation { submission-count: uint, rewards-earned: uint, last-submission-block: uint, verified: bool })
    (fan-data { handle: (string-ascii 32), completed-activities: uint, earned-tokens: uint, 
               registration-block: uint, reputation-score: uint })
    (recipient principal)
)
    (let
        (
            (reward (get reward-per-activity campaign-data))
            (artist-data (unwrap! (map-get? artists { wallet: (get artist campaign-data) }) ERR-ARTIST-NOT-FOUND))
        )
        
        (try! (as-contract (stx-transfer? reward tx-sender recipient)))
        
        (map-set campaigns
            { id: campaign-id }
            (merge campaign-data { remaining-budget: (- (get remaining-budget campaign-data) reward) })
        )
        
        (map-set participations
            { fan: recipient, campaign: campaign-id }
            (merge participation 
                { 
                    rewards-earned: (+ (get rewards-earned participation) reward),
                    last-submission-block: block-height,
                    verified: true
                })
        )
        
        (map-set fans
            { wallet: recipient }
            (merge fan-data 
                { 
                    completed-activities: (+ (get completed-activities fan-data) u1),
                    earned-tokens: (+ (get earned-tokens fan-data) reward),
                    reputation-score: (+ (get reputation-score fan-data) u1)
                })
        )
        
        (map-set artists
            { wallet: (get artist campaign-data) }
            (merge artist-data 
                { total-rewards-distributed: (+ (get total-rewards-distributed artist-data) reward) })
        )
        
        (ok true)
    )
)

;; Deactivate campaign and refund remaining budget to artist
(define-public (close-campaign (campaign-id uint))
    (let
        (
            (validated-id (begin 
                (asserts! (valid-campaign-id campaign-id) ERR-INVALID-INPUT)
                campaign-id))
            (campaign-data (unwrap! (map-get? campaigns { id: validated-id }) ERR-CAMPAIGN-NOT-FOUND))
            (refund (get remaining-budget campaign-data))
        )
        
        (asserts! (is-eq tx-sender (get artist campaign-data)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (get active campaign-data) ERR-CAMPAIGN-INACTIVE)
        
        (map-set campaigns
            { id: validated-id }
            (merge campaign-data { active: false })
        )
        
        (if (> refund u0)
            (try! (as-contract (stx-transfer? refund tx-sender (get artist campaign-data))))
            true
        )
        
        (ok refund)
    )
)

;; Mark an artist as verified by platform administrator
(define-public (verify-artist (artist-wallet principal))
    (let
        (
            (validated-artist (begin 
                (asserts! (valid-principal artist-wallet) ERR-INVALID-INPUT)
                artist-wallet))
            (artist-data (unwrap! (map-get? artists { wallet: validated-artist }) ERR-ARTIST-NOT-FOUND))
        )
        
        (asserts! (is-eq tx-sender admin-address) ERR-UNAUTHORIZED-ACCESS)
        
        (map-set artists
            { wallet: validated-artist }
            (merge artist-data { verified: true })
        )
        (ok true)
    )
)

;; Update the platform commission percentage
(define-public (set-commission (new-percentage uint))
    (begin
        (asserts! (is-eq tx-sender admin-address) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= new-percentage u20) ERR-INVALID-AMOUNT)
        (var-set commission-percentage new-percentage)
        (ok true)
    )
)

;; Withdraw accumulated platform commission fees
(define-public (withdraw-revenue)
    (let
        (
            (amount (var-get platform-revenue))
        )
        
        (asserts! (is-eq tx-sender admin-address) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        
        (try! (as-contract (stx-transfer? amount tx-sender admin-address)))
        (var-set platform-revenue u0)
        (ok amount)
    )
)

;; Retrieve artist profile data
(define-read-only (get-artist (artist-wallet principal))
    (map-get? artists { wallet: artist-wallet })
)

;; Retrieve fan profile data
(define-read-only (get-fan (fan-wallet principal))
    (map-get? fans { wallet: fan-wallet })
)

;; Retrieve campaign configuration and state
(define-read-only (get-campaign (campaign-id uint))
    (map-get? campaigns { id: campaign-id })
)

;; Retrieve fan's participation record for a campaign
(define-read-only (get-participation (fan-wallet principal) (campaign-id uint))
    (map-get? participations { fan: fan-wallet, campaign: campaign-id })
)

;; Retrieve activity proof verification status
(define-read-only (get-proof-status (fan-wallet principal) (campaign-id uint) (submission-index uint))
    (map-get? activity-proofs { fan: fan-wallet, campaign: campaign-id, submission-index: submission-index })
)

;; Get aggregated platform statistics
(define-read-only (get-platform-stats)
    {
        artist-count: (var-get artist-count),
        fan-count: (var-get fan-count),
        campaign-counter: (var-get campaign-counter),
        commission-percentage: (var-get commission-percentage),
        platform-revenue: (var-get platform-revenue)
    }
)

;; Check if a campaign is currently active and accepting submissions
(define-read-only (is-campaign-active (campaign-id uint))
    (match (map-get? campaigns { id: campaign-id })
        campaign-data (and (get active campaign-data) (< block-height (get end-block campaign-data)))
        false
    )
)

;; Calculate blocks remaining until campaign expiration
(define-read-only (get-time-remaining (campaign-id uint))
    (match (map-get? campaigns { id: campaign-id })
        campaign-data 
            (if (< block-height (get end-block campaign-data))
                (some (- (get end-block campaign-data) block-height))
                (some u0))
        none
    )
)