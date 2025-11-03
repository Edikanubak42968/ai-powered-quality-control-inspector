;; Visual Defect Detection System
;; Manages high-speed product inspection data and defect tracking for manufacturing quality control

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-input (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-status (err u105))

;; Defect type constants
(define-constant defect-surface u1)
(define-constant defect-dimensional u2)
(define-constant defect-assembly u3)
(define-constant defect-cosmetic u4)
(define-constant defect-contamination u5)

;; Inspection status constants
(define-constant status-pending u0)
(define-constant status-passed u1)
(define-constant status-failed u2)
(define-constant status-review u3)

;; Data Variables
(define-data-var inspection-counter uint u0)
(define-data-var product-variant-counter uint u0)
(define-data-var inspector-counter uint u0)
(define-data-var detection-threshold uint u950) ;; 95.0% as basis points
(define-data-var system-enabled bool true)

;; Data Maps

;; Store inspection records
(define-map inspections
  { inspection-id: uint }
  {
    product-id: (string-ascii 64),
    variant-id: uint,
    inspector: principal,
    timestamp: uint,
    defect-type: uint,
    defect-count: uint,
    severity-score: uint,
    status: uint,
    camera-station: (string-ascii 32),
    production-line: (string-ascii 32),
    notes: (string-ascii 256)
  }
)

;; Store product variant configurations
(define-map product-variants
  { variant-id: uint }
  {
    variant-name: (string-ascii 64),
    tolerance-level: uint,
    max-defects-allowed: uint,
    inspection-speed: uint,
    enabled: bool,
    created-by: principal,
    created-at: uint
  }
)

;; Track inspector authorizations
(define-map authorized-inspectors
  { inspector: principal }
  {
    authorized: bool,
    total-inspections: uint,
    accuracy-score: uint,
    activated-at: uint
  }
)

;; Track defects by product
(define-map product-defect-summary
  { product-id: (string-ascii 64) }
  {
    total-inspections: uint,
    total-defects: uint,
    last-inspection: uint,
    failure-rate: uint
  }
)

;; Track inspection statistics by type
(define-map defect-type-statistics
  { defect-type: uint }
  {
    occurrence-count: uint,
    last-recorded: uint
  }
)

;; Read-only functions

(define-read-only (get-inspection (inspection-id uint))
  (ok (map-get? inspections { inspection-id: inspection-id }))
)

(define-read-only (get-product-variant (variant-id uint))
  (ok (map-get? product-variants { variant-id: variant-id }))
)

(define-read-only (get-inspector-info (inspector principal))
  (ok (map-get? authorized-inspectors { inspector: inspector }))
)

(define-read-only (get-product-summary (product-id (string-ascii 64)))
  (ok (map-get? product-defect-summary { product-id: product-id }))
)

(define-read-only (get-defect-statistics (defect-type uint))
  (ok (map-get? defect-type-statistics { defect-type: defect-type }))
)

(define-read-only (is-inspector-authorized (inspector principal))
  (match (map-get? authorized-inspectors { inspector: inspector })
    inspector-info (ok (get authorized inspector-info))
    (ok false)
  )
)

(define-read-only (get-detection-threshold)
  (ok (var-get detection-threshold))
)

(define-read-only (get-inspection-counter)
  (ok (var-get inspection-counter))
)

(define-read-only (is-system-enabled)
  (ok (var-get system-enabled))
)

;; Public functions

;; Register a new product variant
(define-public (register-product-variant 
    (variant-name (string-ascii 64))
    (tolerance-level uint)
    (max-defects-allowed uint)
    (inspection-speed uint))
  (let
    (
      (new-variant-id (+ (var-get product-variant-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> tolerance-level u0) err-invalid-input)
    (asserts! (> inspection-speed u0) err-invalid-input)
    
    (map-set product-variants
      { variant-id: new-variant-id }
      {
        variant-name: variant-name,
        tolerance-level: tolerance-level,
        max-defects-allowed: max-defects-allowed,
        inspection-speed: inspection-speed,
        enabled: true,
        created-by: tx-sender,
        created-at: stacks-block-height
      }
    )
    
    (var-set product-variant-counter new-variant-id)
    (ok new-variant-id)
  )
)

;; Authorize an inspector
(define-public (authorize-inspector (inspector principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq inspector contract-owner)) err-invalid-input)
    
    (map-set authorized-inspectors
      { inspector: inspector }
      {
        authorized: true,
        total-inspections: u0,
        accuracy-score: u1000,
        activated-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Record an inspection
(define-public (record-inspection
    (product-id (string-ascii 64))
    (variant-id uint)
    (defect-type uint)
    (defect-count uint)
    (severity-score uint)
    (camera-station (string-ascii 32))
    (production-line (string-ascii 32))
    (notes (string-ascii 256)))
  (let
    (
      (new-inspection-id (+ (var-get inspection-counter) u1))
      (inspector-info (unwrap! (map-get? authorized-inspectors { inspector: tx-sender }) err-unauthorized))
      (variant-info (unwrap! (map-get? product-variants { variant-id: variant-id }) err-not-found))
      (inspection-status (if (is-eq defect-count u0) status-passed status-failed))
    )
    (asserts! (var-get system-enabled) err-invalid-status)
    (asserts! (get authorized inspector-info) err-unauthorized)
    (asserts! (get enabled variant-info) err-invalid-status)
    (asserts! (<= severity-score u1000) err-invalid-input)
    (asserts! (<= defect-type defect-contamination) err-invalid-input)
    (asserts! (>= defect-type defect-surface) err-invalid-input)
    
    ;; Record inspection
    (map-set inspections
      { inspection-id: new-inspection-id }
      {
        product-id: product-id,
        variant-id: variant-id,
        inspector: tx-sender,
        timestamp: stacks-block-height,
        defect-type: defect-type,
        defect-count: defect-count,
        severity-score: severity-score,
        status: inspection-status,
        camera-station: camera-station,
        production-line: production-line,
        notes: notes
      }
    )
    
    ;; Update inspector stats
    (map-set authorized-inspectors
      { inspector: tx-sender }
      (merge inspector-info { total-inspections: (+ (get total-inspections inspector-info) u1) })
    )
    
    ;; Update product summary
    (match (map-get? product-defect-summary { product-id: product-id })
      existing-summary
        (let
          (
            (new-total-inspections (+ (get total-inspections existing-summary) u1))
            (new-total-defects (+ (get total-defects existing-summary) defect-count))
            (new-failure-rate (/ (* new-total-defects u1000) new-total-inspections))
          )
          (map-set product-defect-summary
            { product-id: product-id }
            {
              total-inspections: new-total-inspections,
              total-defects: new-total-defects,
              last-inspection: stacks-block-height,
              failure-rate: new-failure-rate
            }
          )
        )
      ;; Create new summary if doesn't exist
      (map-set product-defect-summary
        { product-id: product-id }
        {
          total-inspections: u1,
          total-defects: defect-count,
          last-inspection: stacks-block-height,
          failure-rate: (if (> defect-count u0) u1000 u0)
        }
      )
    )
    
    ;; Update defect type statistics
    (if (> defect-count u0)
      (match (map-get? defect-type-statistics { defect-type: defect-type })
        existing-stats
          (map-set defect-type-statistics
            { defect-type: defect-type }
            {
              occurrence-count: (+ (get occurrence-count existing-stats) u1),
              last-recorded: stacks-block-height
            }
          )
        (map-set defect-type-statistics
          { defect-type: defect-type }
          {
            occurrence-count: u1,
            last-recorded: stacks-block-height
          }
        )
      )
      true
    )
    
    (var-set inspection-counter new-inspection-id)
    (ok new-inspection-id)
  )
)

;; Update inspection status (for review scenarios)
(define-public (update-inspection-status (inspection-id uint) (new-status uint))
  (let
    (
      (inspection (unwrap! (map-get? inspections { inspection-id: inspection-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-status status-review) err-invalid-input)
    
    (map-set inspections
      { inspection-id: inspection-id }
      (merge inspection { status: new-status })
    )
    (ok true)
  )
)

;; Administrative functions

(define-public (set-detection-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-threshold u1000) err-invalid-input)
    (asserts! (>= new-threshold u500) err-invalid-input)
    (var-set detection-threshold new-threshold)
    (ok true)
  )
)

(define-public (toggle-system (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set system-enabled enabled)
    (ok true)
  )
)

(define-public (revoke-inspector (inspector principal))
  (let
    (
      (inspector-info (unwrap! (map-get? authorized-inspectors { inspector: inspector }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-inspectors
      { inspector: inspector }
      (merge inspector-info { authorized: false })
    )
    (ok true)
  )
)

(define-public (disable-product-variant (variant-id uint))
  (let
    (
      (variant (unwrap! (map-get? product-variants { variant-id: variant-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set product-variants
      { variant-id: variant-id }
      (merge variant { enabled: false })
    )
    (ok true)
  )
)


;; title: visual-defect-detection-system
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

