;; Peer-to-Peer Skill Credential System Smart Contract
;; Enables transparent, consensus-driven skill validation where evaluators assess candidates
;; and earn reputation for accurate evaluations. Candidates receive blockchain-verified credentials
;; while the system maintains quality through reputation scoring and consensus mechanisms.

;; Administrative principal authorized to register new skill types
(define-constant contract-administrator tx-sender)

;; Minimum number of evaluators needed to complete an assessment
(define-constant minimum-required-evaluators u3)

;; Score threshold (out of 100) required to earn certification
(define-constant certification-score-threshold u70)

;; Maximum number of evaluators permitted per assessment
(define-constant maximum-allowed-evaluators u20)

;; Maximum allowed deviation from mean score to maintain consensus
(define-constant maximum-consensus-deviation u15)

;; Reputation points deducted for outlier evaluations
(define-constant outlier-reputation-penalty u5)

;; Reputation points awarded for consensus evaluations
(define-constant consensus-reputation-reward u2)

;; Operation failed: caller lacks required permissions
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))

;; Operation failed: user profile already exists
(define-constant ERR-USER-ALREADY-REGISTERED (err u101))

;; Operation failed: user profile not found
(define-constant ERR-USER-NOT-REGISTERED (err u102))

;; Operation failed: insufficient evaluators to finalize
(define-constant ERR-INSUFFICIENT-EVALUATORS (err u103))

;; Operation failed: evaluation already exists or evaluator already submitted
(define-constant ERR-EVALUATION-EXISTS (err u104))

;; Operation failed: maximum evaluator limit reached
(define-constant ERR-MAX-EVALUATORS-REACHED (err u105))

;; Operation failed: score or threshold value out of valid range
(define-constant ERR-INVALID-SCORE-RANGE (err u106))

;; Operation failed: skill identifier not found in registry
(define-constant ERR-SKILL-NOT-FOUND (err u107))

;; Operation failed: input parameter validation failed
(define-constant ERR-INVALID-INPUT (err u108))

;; Stores comprehensive user profile including certifications and reputation metrics
(define-map user-profiles 
    principal 
    {
        is-active: bool,
        certified-skills: (list 20 uint),
        global-reputation: uint,
        total-evaluations-given: uint,
        outlier-evaluation-count: uint
    }
)

;; Tracks evaluator performance and reputation within specific skill domains
(define-map evaluator-skill-reputation
    {evaluator: principal, skill-id: uint}
    {
        domain-reputation: uint,
        domain-evaluation-count: uint,
        consensus-evaluation-count: uint
    }
)

;; Registry of available skills with metadata and certification requirements
(define-map skill-definitions 
    uint 
    {
        skill-title: (string-ascii 50),
        skill-details: (string-ascii 200),
        passing-threshold: uint,
        skill-category: (string-ascii 50)
    }
)

;; Tracks ongoing evaluations with scores, evaluators, and consensus metrics
(define-map active-evaluations
    {skill-id: uint, candidate: principal}
    {
        evaluator-list: (list 20 principal),
        score-list: (list 20 uint),
        is-certified: bool,
        started-at-block: uint,
        average-score: uint,
        score-variance: uint
    }
)

;; Counter for generating unique skill identifiers
(define-data-var next-skill-identifier uint u0)

;; Verifies that a skill exists in the definitions registry
(define-private (skill-exists (skill-id uint))
    (is-some (map-get? skill-definitions skill-id))
)

;; Validates that a long-form string meets length requirements
(define-private (validate-long-string (text (string-ascii 200)))
    (and 
        (> (len text) u0)
        (<= (len text) u200)
    )
)

;; Validates that a short-form string meets length requirements
(define-private (validate-short-string (text (string-ascii 50)))
    (and 
        (> (len text) u0)
        (<= (len text) u50)
    )
)

;; Validates skill title format and length
(define-private (validate-skill-title (title (string-ascii 50)))
    (and 
        (> (len title) u0)
        (<= (len title) u50)
    )
)

;; Validates category name format and length
(define-private (validate-category-name (category (string-ascii 50)))
    (and 
        (> (len category) u0)
        (<= (len category) u50)
    )
)

;; Validates description text format and length
(define-private (validate-description-text (description (string-ascii 200)))
    (and 
        (> (len description) u0)
        (<= (len description) u200)
    )
)

;; Calculates the square of a number for variance calculations
(define-private (calculate-square (value uint))
    (* value value)
)

;; Computes the arithmetic mean of a list of score values
(define-private (calculate-mean (scores (list 20 uint)))
    (let (
        (sum (fold + scores u0))
        (count (len scores))
    )
    (if (> count u0)
        (/ sum count)
        u0
    ))
)

;; Calculates the squared deviation of a score from the mean
(define-private (calculate-squared-deviation (score uint) (mean uint))
    (calculate-square (if (> score mean) 
        (- score mean)
        (- mean score)
    ))
)

;; Computes standard deviation to measure score distribution variance
(define-private (calculate-standard-deviation (scores (list 20 uint)) (mean uint))
    (let (
        (count (len scores))
        (deviations (map calculate-squared-deviation scores (list count mean)))
        (variance (fold + deviations u0))
    )
    (if (> count u1)
        (approximate-square-root (/ variance (- count u1)))
        u0
    ))
)

;; Provides integer approximation of square root
(define-private (approximate-square-root (number uint))
    (let ((initial-guess (/ number u2)))
        (if (>= initial-guess number)
            u1
            initial-guess
        )
    )
)

;; Adjusts evaluator reputation based on consensus participation
(define-private (adjust-evaluator-reputation (evaluator principal) (skill-id uint) (within-consensus bool))
    (begin
        (let (
            (current-user-profile (unwrap! (map-get? user-profiles evaluator) false))
            (current-skill-reputation (default-to 
                {domain-reputation: u0, domain-evaluation-count: u0, consensus-evaluation-count: u0}
                (map-get? evaluator-skill-reputation {evaluator: evaluator, skill-id: skill-id})))
        )
            ;; Update global reputation and evaluation statistics
            (map-set user-profiles evaluator
                (merge current-user-profile {
                    global-reputation: (if within-consensus
                        (+ (get global-reputation current-user-profile) consensus-reputation-reward)
                        (if (> (get global-reputation current-user-profile) outlier-reputation-penalty)
                            (- (get global-reputation current-user-profile) outlier-reputation-penalty)
                            u0
                        )),
                    total-evaluations-given: (+ (get total-evaluations-given current-user-profile) u1),
                    outlier-evaluation-count: (if within-consensus
                        (get outlier-evaluation-count current-user-profile)
                        (+ (get outlier-evaluation-count current-user-profile) u1)
                    )
                })
            )
            
            ;; Update domain-specific reputation metrics
            (map-set evaluator-skill-reputation
                {evaluator: evaluator, skill-id: skill-id}
                {
                    domain-reputation: (if within-consensus
                        (+ (get domain-reputation current-skill-reputation) consensus-reputation-reward)
                        (if (> (get domain-reputation current-skill-reputation) outlier-reputation-penalty)
                            (- (get domain-reputation current-skill-reputation) outlier-reputation-penalty)
                            u0
                        )),
                    domain-evaluation-count: (+ (get domain-evaluation-count current-skill-reputation) u1),
                    consensus-evaluation-count: (if within-consensus
                        (+ (get consensus-evaluation-count current-skill-reputation) u1)
                        (get consensus-evaluation-count current-skill-reputation)
                    )
                }
            )
        )
        true
    )
)

;; Generates and increments the next available skill identifier
(define-private (generate-skill-identifier)
    (let ((current-identifier (var-get next-skill-identifier)))
        (var-set next-skill-identifier (+ current-identifier u1))
        current-identifier
    )
)

;; Evaluates if an evaluator's score falls within consensus bounds
(define-private (evaluate-consensus-participation (evaluator principal) (score uint) (mean uint) (variance uint) (skill-id uint))
    (let (
        (deviation-from-mean (if (> score mean)
            (- score mean)
            (- mean score)
        ))
    )
        (adjust-evaluator-reputation 
            evaluator 
            skill-id
            (< deviation-from-mean maximum-consensus-deviation)
        )
    )
)

;; Creates a new user profile for platform participation
(define-public (register-user)
    (let ((user tx-sender))
        (asserts! (is-none (map-get? user-profiles user)) ERR-USER-ALREADY-REGISTERED)
        (ok (map-set user-profiles 
            user
            {
                is-active: true,
                certified-skills: (list ),
                global-reputation: u0,
                total-evaluations-given: u0,
                outlier-evaluation-count: u0
            }
        ))
    )
)

;; Registers a new skill type in the platform (administrator only)
(define-public (create-skill (title (string-ascii 50)) (details (string-ascii 200)) (threshold uint) (category (string-ascii 50)))
    (let ((new-skill-identifier (generate-skill-identifier)))
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-skill-title title) ERR-INVALID-INPUT)
        (asserts! (validate-description-text details) ERR-INVALID-INPUT)
        (asserts! (validate-category-name category) ERR-INVALID-INPUT)
        (asserts! (<= threshold maximum-allowed-evaluators) ERR-INVALID-SCORE-RANGE)
        (asserts! (> threshold u0) ERR-INVALID-INPUT)
        
        (ok (map-set skill-definitions 
            new-skill-identifier
            {
                skill-title: title,
                skill-details: details,
                passing-threshold: threshold,
                skill-category: category
            }
        ))
    )
)

;; Initiates a new evaluation process for a specific skill
(define-public (request-evaluation (skill-id uint))
    (let ((candidate tx-sender))
        (asserts! (skill-exists skill-id) ERR-SKILL-NOT-FOUND)
        (asserts! (is-some (map-get? user-profiles candidate)) ERR-USER-NOT-REGISTERED)
        (asserts! (is-none (map-get? active-evaluations {skill-id: skill-id, candidate: candidate})) ERR-EVALUATION-EXISTS)
        
        (ok (map-set active-evaluations
            {skill-id: skill-id, candidate: candidate}
            {
                evaluator-list: (list ),
                score-list: (list ),
                is-certified: false,
                started-at-block: block-height,
                average-score: u0,
                score-variance: u0
            }
        ))
    )
)

;; Records an evaluator's assessment score for a candidate
(define-public (submit-evaluation (skill-id uint) (candidate principal) (score uint))
    (let (
        (evaluator tx-sender)
        (current-evaluation (unwrap! (map-get? active-evaluations {skill-id: skill-id, candidate: candidate}) ERR-USER-NOT-REGISTERED))
        (existing-evaluators (get evaluator-list current-evaluation))
        (existing-scores (get score-list current-evaluation))
        )
        (asserts! (skill-exists skill-id) ERR-SKILL-NOT-FOUND)
        (asserts! (is-some (map-get? user-profiles evaluator)) ERR-USER-NOT-REGISTERED)
        (asserts! (not (is-eq evaluator candidate)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= score u100) ERR-INVALID-SCORE-RANGE)
        (asserts! (is-none (index-of existing-evaluators evaluator)) ERR-EVALUATION-EXISTS)
        (asserts! (< (len existing-evaluators) maximum-allowed-evaluators) ERR-MAX-EVALUATORS-REACHED)
        
        (asserts! (< (len existing-evaluators) u20) ERR-MAX-EVALUATORS-REACHED)
        (asserts! (< (len existing-scores) u20) ERR-MAX-EVALUATORS-REACHED)
        
        (let (
            (updated-evaluators (unwrap! (as-max-len? (append existing-evaluators evaluator) u20) ERR-MAX-EVALUATORS-REACHED))
            (updated-scores (unwrap! (as-max-len? (append existing-scores score) u20) ERR-MAX-EVALUATORS-REACHED))
            (updated-mean (calculate-mean updated-scores))
        )
            (ok (map-set active-evaluations
                {skill-id: skill-id, candidate: candidate}
                (merge current-evaluation {
                    evaluator-list: updated-evaluators,
                    score-list: updated-scores,
                    average-score: updated-mean,
                    score-variance: (calculate-standard-deviation updated-scores updated-mean)
                })
            ))
        )
    )
)

;; Completes evaluation process and determines certification outcome
(define-public (finalize-evaluation (skill-id uint))
    (let (
        (candidate tx-sender)
        (current-evaluation (unwrap! (map-get? active-evaluations {skill-id: skill-id, candidate: candidate}) ERR-USER-NOT-REGISTERED))
        (collected-scores (get score-list current-evaluation))
        (collected-evaluators (get evaluator-list current-evaluation))
        (calculated-mean (get average-score current-evaluation))
        (calculated-variance (get score-variance current-evaluation))
        (total-evaluators (len collected-evaluators))
        )
        (asserts! (skill-exists skill-id) ERR-SKILL-NOT-FOUND)
        (asserts! (>= total-evaluators minimum-required-evaluators) ERR-INSUFFICIENT-EVALUATORS)
        
        ;; Update reputation for all participating evaluators
        (map evaluate-consensus-participation 
            collected-evaluators 
            collected-scores
            (list total-evaluators calculated-mean)
            (list total-evaluators calculated-variance)
            (list total-evaluators skill-id)
        )
        
        ;; Record final certification decision
        (ok (map-set active-evaluations
            {skill-id: skill-id, candidate: candidate}
            (merge current-evaluation {
                is-certified: (>= calculated-mean certification-score-threshold)
            })
        ))
    )
)

;; Retrieves complete user profile data
(define-read-only (get-user-profile (user principal))
    (map-get? user-profiles user)
)

;; Retrieves skill definition and metadata
(define-read-only (get-skill-info (skill-id uint))
    (map-get? skill-definitions skill-id)
)

;; Retrieves evaluation progress and results
(define-read-only (get-evaluation-status (skill-id uint) (candidate principal))
    (map-get? active-evaluations {skill-id: skill-id, candidate: candidate})
)

;; Returns count of evaluators for a specific evaluation
(define-read-only (get-evaluator-count (skill-id uint) (candidate principal))
    (match (map-get? active-evaluations {skill-id: skill-id, candidate: candidate})
        evaluation (len (get evaluator-list evaluation))
        u0
    )
)

;; Returns user's overall platform reputation score
(define-read-only (get-user-reputation (user principal))
    (match (map-get? user-profiles user)
        profile (get global-reputation profile)
        u0
    )
)

;; Returns user's reputation within a specific skill domain
(define-read-only (get-skill-reputation (user principal) (skill-id uint))
    (get domain-reputation (default-to 
        {domain-reputation: u0, domain-evaluation-count: u0, consensus-evaluation-count: u0}
        (map-get? evaluator-skill-reputation {evaluator: user, skill-id: skill-id})))
)

;; Returns comprehensive evaluation data and analytics
(define-read-only (get-evaluation-details (skill-id uint) (candidate principal))
    (map-get? active-evaluations {skill-id: skill-id, candidate: candidate})
)