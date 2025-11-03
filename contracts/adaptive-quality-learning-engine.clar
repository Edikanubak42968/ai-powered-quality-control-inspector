;; Adaptive Quality Learning Engine
;; Learns from quality data, adapts inspection criteria, and provides statistical process control insights

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-insufficient-data (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-threshold-exceeded (err u205))

;; Quality trend constants
(define-constant trend-improving u1)
(define-constant trend-stable u2)
(define-constant trend-declining u3)
(define-constant trend-critical u4)

;; Learning mode constants
(define-constant mode-training u1)
(define-constant mode-adaptive u2)
(define-constant mode-production u3)

;; Data Variables
(define-data-var quality-report-counter uint u0)
(define-data-var learning-session-counter uint u0)
(define-data-var alert-counter uint u0)
(define-data-var global-quality-score uint u1000) ;; 100.0% as basis points
(define-data-var learning-mode uint mode-production)
(define-data-var min-data-points uint u50)
(define-data-var system-active bool true)

;; Data Maps

;; Store quality learning sessions
(define-map learning-sessions
  { session-id: uint }
  {
    session-name: (string-ascii 64),
    started-by: principal,
    start-time: uint,
    end-time: uint,
    samples-processed: uint,
    learning-rate: uint,
    accuracy-improvement: uint,
    status: uint,
    notes: (string-ascii 256)
  }
)

;; Store quality reports and analytics
(define-map quality-reports
  { report-id: uint }
  {
    production-line: (string-ascii 32),
    reporting-period: uint,
    total-products: uint,
    defective-products: uint,
    defect-rate: uint,
    quality-trend: uint,
    spc-violations: uint,
    generated-by: principal,
    generated-at: uint
  }
)

;; Store adaptive criteria configurations
(define-map adaptive-criteria
  { criteria-id: (string-ascii 64) }
  {
    base-threshold: uint,
    current-threshold: uint,
    adjustment-factor: uint,
    last-updated: uint,
    update-count: uint,
    enabled: bool
  }
)

;; Track quality alerts and anomalies
(define-map quality-alerts
  { alert-id: uint }
  {
    alert-type: (string-ascii 32),
    production-line: (string-ascii 32),
    severity: uint,
    description: (string-ascii 256),
    triggered-at: uint,
    acknowledged: bool,
    resolved: bool
  }
)

;; Store statistical process control data
(define-map spc-metrics
  { metric-id: (string-ascii 64) }
  {
    mean-value: uint,
    std-deviation: uint,
    upper-control-limit: uint,
    lower-control-limit: uint,
    sample-size: uint,
    last-calculated: uint
  }
)

;; Track defect patterns over time
(define-map defect-patterns
  { pattern-id: (string-ascii 64) }
  {
    defect-category: (string-ascii 32),
    occurrence-frequency: uint,
    trend-direction: uint,
    root-causes: (string-ascii 256),
    first-observed: uint,
    last-observed: uint,
    severity-level: uint
  }
)

;; Store operator feedback for learning
(define-map operator-feedback
  { feedback-id: uint }
  {
    operator: principal,
    inspection-reference: uint,
    feedback-type: (string-ascii 32),
    accuracy-rating: uint,
    comments: (string-ascii 256),
    submitted-at: uint,
    incorporated: bool
  }
)

;; Read-only functions

(define-read-only (get-learning-session (session-id uint))
  (ok (map-get? learning-sessions { session-id: session-id }))
)

(define-read-only (get-quality-report (report-id uint))
  (ok (map-get? quality-reports { report-id: report-id }))
)

(define-read-only (get-adaptive-criteria (criteria-id (string-ascii 64)))
  (ok (map-get? adaptive-criteria { criteria-id: criteria-id }))
)

(define-read-only (get-quality-alert (alert-id uint))
  (ok (map-get? quality-alerts { alert-id: alert-id }))
)

(define-read-only (get-spc-metrics (metric-id (string-ascii 64)))
  (ok (map-get? spc-metrics { metric-id: metric-id }))
)

(define-read-only (get-defect-pattern (pattern-id (string-ascii 64)))
  (ok (map-get? defect-patterns { pattern-id: pattern-id }))
)

(define-read-only (get-global-quality-score)
  (ok (var-get global-quality-score))
)

(define-read-only (get-learning-mode)
  (ok (var-get learning-mode))
)

(define-read-only (get-report-counter)
  (ok (var-get quality-report-counter))
)

(define-read-only (is-system-active)
  (ok (var-get system-active))
)

;; Public functions

;; Start a new learning session
(define-public (start-learning-session
    (session-name (string-ascii 64))
    (learning-rate uint)
    (notes (string-ascii 256)))
  (let
    (
      (new-session-id (+ (var-get learning-session-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (var-get system-active) err-unauthorized)
    (asserts! (<= learning-rate u1000) err-invalid-input)
    (asserts! (> learning-rate u0) err-invalid-input)
    
    (map-set learning-sessions
      { session-id: new-session-id }
      {
        session-name: session-name,
        started-by: tx-sender,
        start-time: stacks-block-height,
        end-time: u0,
        samples-processed: u0,
        learning-rate: learning-rate,
        accuracy-improvement: u0,
        status: mode-training,
        notes: notes
      }
    )
    
    (var-set learning-session-counter new-session-id)
    (ok new-session-id)
  )
)

;; Generate quality report
(define-public (generate-quality-report
    (production-line (string-ascii 32))
    (reporting-period uint)
    (total-products uint)
    (defective-products uint)
    (spc-violations uint))
  (let
    (
      (new-report-id (+ (var-get quality-report-counter) u1))
      (defect-rate (if (> total-products u0)
                      (/ (* defective-products u1000) total-products)
                      u0))
      (quality-trend (calculate-quality-trend defect-rate))
    )
    (asserts! (var-get system-active) err-unauthorized)
    (asserts! (> total-products u0) err-invalid-input)
    (asserts! (<= defective-products total-products) err-invalid-input)
    
    (map-set quality-reports
      { report-id: new-report-id }
      {
        production-line: production-line,
        reporting-period: reporting-period,
        total-products: total-products,
        defective-products: defective-products,
        defect-rate: defect-rate,
        quality-trend: quality-trend,
        spc-violations: spc-violations,
        generated-by: tx-sender,
        generated-at: stacks-block-height
      }
    )
    
    ;; Trigger alert if quality is declining
    (if (or (is-eq quality-trend trend-declining) (is-eq quality-trend trend-critical))
      (trigger-quality-alert production-line "Quality Decline Detected" defect-rate)
      true
    )
    
    (var-set quality-report-counter new-report-id)
    (ok new-report-id)
  )
)

;; Configure adaptive criteria
(define-public (configure-adaptive-criteria
    (criteria-id (string-ascii 64))
    (base-threshold uint)
    (adjustment-factor uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= base-threshold u1000) err-invalid-input)
    (asserts! (<= adjustment-factor u500) err-invalid-input)
    
    (map-set adaptive-criteria
      { criteria-id: criteria-id }
      {
        base-threshold: base-threshold,
        current-threshold: base-threshold,
        adjustment-factor: adjustment-factor,
        last-updated: stacks-block-height,
        update-count: u0,
        enabled: true
      }
    )
    (ok true)
  )
)

;; Update adaptive criteria based on learning
(define-public (adapt-criteria
    (criteria-id (string-ascii 64))
    (performance-score uint))
  (let
    (
      (criteria (unwrap! (map-get? adaptive-criteria { criteria-id: criteria-id }) err-not-found))
      (adjustment (/ (* (get adjustment-factor criteria) performance-score) u1000))
      (new-threshold (+ (get current-threshold criteria) adjustment))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get enabled criteria) err-unauthorized)
    (asserts! (<= performance-score u1000) err-invalid-input)
    
    (map-set adaptive-criteria
      { criteria-id: criteria-id }
      {
        base-threshold: (get base-threshold criteria),
        current-threshold: new-threshold,
        adjustment-factor: (get adjustment-factor criteria),
        last-updated: stacks-block-height,
        update-count: (+ (get update-count criteria) u1),
        enabled: true
      }
    )
    (ok new-threshold)
  )
)

;; Record defect pattern
(define-public (record-defect-pattern
    (pattern-id (string-ascii 64))
    (defect-category (string-ascii 32))
    (occurrence-frequency uint)
    (trend-direction uint)
    (root-causes (string-ascii 256))
    (severity-level uint))
  (begin
    (asserts! (var-get system-active) err-unauthorized)
    (asserts! (<= trend-direction trend-critical) err-invalid-input)
    (asserts! (<= severity-level u1000) err-invalid-input)
    
    (match (map-get? defect-patterns { pattern-id: pattern-id })
      existing-pattern
        ;; Update existing pattern
        (map-set defect-patterns
          { pattern-id: pattern-id }
          {
            defect-category: defect-category,
            occurrence-frequency: (+ (get occurrence-frequency existing-pattern) occurrence-frequency),
            trend-direction: trend-direction,
            root-causes: root-causes,
            first-observed: (get first-observed existing-pattern),
            last-observed: stacks-block-height,
            severity-level: severity-level
          }
        )
      ;; Create new pattern
      (map-set defect-patterns
        { pattern-id: pattern-id }
        {
          defect-category: defect-category,
          occurrence-frequency: occurrence-frequency,
          trend-direction: trend-direction,
          root-causes: root-causes,
          first-observed: stacks-block-height,
          last-observed: stacks-block-height,
          severity-level: severity-level
        }
      )
    )
    (ok true)
  )
)

;; Update SPC metrics
(define-public (update-spc-metrics
    (metric-id (string-ascii 64))
    (mean-value uint)
    (std-deviation uint)
    (sample-size uint))
  (let
    (
      (ucl (+ mean-value (* std-deviation u3)))
      (lcl (if (>= mean-value (* std-deviation u3))
              (- mean-value (* std-deviation u3))
              u0))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= sample-size (var-get min-data-points)) err-insufficient-data)
    (asserts! (> std-deviation u0) err-invalid-input)
    
    (map-set spc-metrics
      { metric-id: metric-id }
      {
        mean-value: mean-value,
        std-deviation: std-deviation,
        upper-control-limit: ucl,
        lower-control-limit: lcl,
        sample-size: sample-size,
        last-calculated: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Submit operator feedback
(define-public (submit-operator-feedback
    (inspection-reference uint)
    (feedback-type (string-ascii 32))
    (accuracy-rating uint)
    (comments (string-ascii 256)))
  (let
    (
      (feedback-id (+ (var-get alert-counter) u1))
    )
    (asserts! (var-get system-active) err-unauthorized)
    (asserts! (<= accuracy-rating u1000) err-invalid-input)
    (asserts! (> accuracy-rating u0) err-invalid-input)
    
    (map-set operator-feedback
      { feedback-id: feedback-id }
      {
        operator: tx-sender,
        inspection-reference: inspection-reference,
        feedback-type: feedback-type,
        accuracy-rating: accuracy-rating,
        comments: comments,
        submitted-at: stacks-block-height,
        incorporated: false
      }
    )
    (ok feedback-id)
  )
)

;; Acknowledge quality alert
(define-public (acknowledge-alert (alert-id uint))
  (let
    (
      (alert (unwrap! (map-get? quality-alerts { alert-id: alert-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set quality-alerts
      { alert-id: alert-id }
      (merge alert { acknowledged: true })
    )
    (ok true)
  )
)

;; Resolve quality alert
(define-public (resolve-alert (alert-id uint))
  (let
    (
      (alert (unwrap! (map-get? quality-alerts { alert-id: alert-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get acknowledged alert) err-unauthorized)
    (map-set quality-alerts
      { alert-id: alert-id }
      (merge alert { resolved: true })
    )
    (ok true)
  )
)

;; Administrative functions

(define-public (set-learning-mode (new-mode uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-mode mode-production) err-invalid-input)
    (asserts! (>= new-mode mode-training) err-invalid-input)
    (var-set learning-mode new-mode)
    (ok true)
  )
)

(define-public (update-global-quality-score (new-score uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-score u1000) err-invalid-input)
    (var-set global-quality-score new-score)
    (ok true)
  )
)

(define-public (toggle-system (active bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set system-active active)
    (ok true)
  )
)

;; Private helper functions

(define-private (calculate-quality-trend (defect-rate uint))
  (if (<= defect-rate u30)
    trend-improving
    (if (<= defect-rate u100)
      trend-stable
      (if (<= defect-rate u300)
        trend-declining
        trend-critical
      )
    )
  )
)

(define-private (trigger-quality-alert 
    (production-line (string-ascii 32))
    (description (string-ascii 256))
    (severity uint))
  (let
    (
      (new-alert-id (+ (var-get alert-counter) u1))
    )
    (map-set quality-alerts
      { alert-id: new-alert-id }
      {
        alert-type: "quality-decline",
        production-line: production-line,
        severity: severity,
        description: description,
        triggered-at: stacks-block-height,
        acknowledged: false,
        resolved: false
      }
    )
    (var-set alert-counter new-alert-id)
    true
  )
)


;; title: adaptive-quality-learning-engine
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

