;; QuestChain Smart Contract
;; A decentralized gaming platform where quest-givers create challenges
;; and adventurers earn rewards by completing them

;; Constants
(define-constant contract-master tx-sender)
(define-constant err-master-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-already-claimed (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-invalid-status (err u107))

;; Data Variables
(define-data-var quest-nonce uint u0)
(define-data-var completion-nonce uint u0)
(define-data-var treasury-tax-percentage uint u5) ;; 5% treasury tax

;; Data Maps
(define-map quests
    uint
    {
        quest-giver: principal,
        quest-name: (string-ascii 100),
        objectives: (string-utf8 500),
        treasure-amount: uint,
        quest-state: (string-ascii 20),
        champion: (optional principal),
        posted-at: uint
    }
)

(define-map completions
    uint
    {
        quest-id: uint,
        adventurer: principal,
        proof-hash: (string-ascii 64),
        completion-notes: (string-utf8 300),
        completed-at: uint,
        quest-state: (string-ascii 20)
    }
)

(define-map quest-completions
    { quest-id: uint, completion-id: uint }
    bool
)

(define-map adventurer-wealth
    principal
    uint
)

;; Private Functions
(define-private (get-next-quest-id)
    (let ((current-nonce (var-get quest-nonce)))
        (var-set quest-nonce (+ current-nonce u1))
        current-nonce
    )
)

(define-private (get-next-completion-id)
    (let ((current-nonce (var-get completion-nonce)))
        (var-set completion-nonce (+ current-nonce u1))
        current-nonce
    )
)

(define-private (calculate-treasury-tax (amount uint))
    (/ (* amount (var-get treasury-tax-percentage)) u100)
)

;; Public Functions

;; Post a new quest
(define-public (post-quest (quest-name (string-ascii 100)) (objectives (string-utf8 500)) (treasure-amount uint))
    (let
        (
            (quest-id (get-next-quest-id))
        )
        (asserts! (> treasure-amount u0) err-invalid-amount)
        (try! (stx-transfer? treasure-amount tx-sender (as-contract tx-sender)))
        (map-set quests quest-id {
            quest-giver: tx-sender,
            quest-name: quest-name,
            objectives: objectives,
            treasure-amount: treasure-amount,
            quest-state: "open",
            champion: none,
            posted-at: stacks-block-height
        })
        (ok quest-id)
    )
)

;; Submit quest completion
(define-public (submit-completion (quest-id uint) (proof-hash (string-ascii 64)) (completion-notes (string-utf8 300)))
    (let
        (
            (completion-id (get-next-completion-id))
            (quest (unwrap! (map-get? quests quest-id) err-not-found))
        )
        (asserts! (is-eq (get quest-state quest) "open") err-invalid-status)
        (map-set completions completion-id {
            quest-id: quest-id,
            adventurer: tx-sender,
            proof-hash: proof-hash,
            completion-notes: completion-notes,
            completed-at: stacks-block-height,
            quest-state: "pending"
        })
        (map-set quest-completions { quest-id: quest-id, completion-id: completion-id } true)
        (ok completion-id)
    )
)

;; Verify completion and award treasure
(define-public (verify-completion (quest-id uint) (completion-id uint))
    (let
        (
            (quest (unwrap! (map-get? quests quest-id) err-not-found))
            (completion (unwrap! (map-get? completions completion-id) err-not-found))
            (treasure-amount (get treasure-amount quest))
            (treasury-tax (calculate-treasury-tax treasure-amount))
            (adventurer-treasure (- treasure-amount treasury-tax))
        )
        (asserts! (is-eq (get quest-giver quest) tx-sender) err-unauthorized)
        (asserts! (is-eq (get quest-state quest) "open") err-invalid-status)
        (asserts! (is-eq (get quest-id completion) quest-id) err-not-found)
        
        ;; Update quest state
        (map-set quests quest-id (merge quest {
            quest-state: "completed",
            champion: (some (get adventurer completion))
        }))
        
        ;; Update completion state
        (map-set completions completion-id (merge completion {
            quest-state: "accepted"
        }))
        
        ;; Distribute treasure
        (try! (as-contract (stx-transfer? adventurer-treasure tx-sender (get adventurer completion))))
        (try! (as-contract (stx-transfer? treasury-tax tx-sender contract-master)))
        
        (ok true)
    )
)

;; Abandon quest and refund quest-giver
(define-public (abandon-quest (quest-id uint))
    (let
        (
            (quest (unwrap! (map-get? quests quest-id) err-not-found))
        )
        (asserts! (is-eq (get quest-giver quest) tx-sender) err-unauthorized)
        (asserts! (is-eq (get quest-state quest) "open") err-invalid-status)
        
        ;; Update quest state
        (map-set quests quest-id (merge quest {
            quest-state: "cancelled"
        }))
        
        ;; Refund the quest-giver
        (try! (as-contract (stx-transfer? (get treasure-amount quest) tx-sender (get quest-giver quest))))
        
        (ok true)
    )
)

;; Update treasury tax (master only)
(define-public (set-treasury-tax (new-tax uint))
    (begin
        (asserts! (is-eq tx-sender contract-master) err-master-only)
        (asserts! (<= new-tax u20) err-invalid-amount) ;; Max 20% tax
        (var-set treasury-tax-percentage new-tax)
        (ok true)
    )
)

;; Read-only functions

(define-read-only (get-quest (quest-id uint))
    (map-get? quests quest-id)
)

(define-read-only (get-completion (completion-id uint))
    (map-get? completions completion-id)
)

(define-read-only (get-treasury-tax)
    (var-get treasury-tax-percentage)
)

(define-read-only (get-quest-count)
    (var-get quest-nonce)
)

(define-read-only (get-completion-count)
    (var-get completion-nonce)
)

(define-read-only (is-completion-for-quest (quest-id uint) (completion-id uint))
    (default-to false (map-get? quest-completions { quest-id: quest-id, completion-id: completion-id }))
)