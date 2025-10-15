;; Ambulance Operations Smart Contract
;; Manages ambulance usage, maintenance, and operational costs for village fund

;; Error constants
(define-constant ERR-NOT-AUTHORIZED u1)
(define-constant ERR-VEHICLE-NOT-FOUND u2)
(define-constant ERR-INVALID-INPUT u3)
(define-constant ERR-MAINTENANCE-NOT-DUE u4)
(define-constant ERR-VEHICLE-IN-USE u5)
(define-constant ERR-INSUFFICIENT-FUNDS u6)
(define-constant ERR-RESPONSE-NOT-FOUND u7)
(define-constant ERR-MAINTENANCE-NOT-FOUND u8)
(define-constant ERR-INVALID-PRIORITY u9)
(define-constant ERR-VEHICLE-NOT-OPERATIONAL u10)
(define-constant ERR-DUPLICATE-RESPONSE u11)
(define-constant ERR-INVALID-STATUS u12)

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant PRIORITY-EMERGENCY u3)
(define-constant PRIORITY-URGENT u2)
(define-constant PRIORITY-ROUTINE u1)
(define-constant MAX-RESPONSE-TIME u720) ;; 5 hours in minutes
(define-constant MAX-USAGE-DURATION u2880) ;; 2 days in minutes
(define-constant MAINTENANCE-INTERVAL u4320) ;; ~30 days in blocks
(define-constant FUEL-COST-PER-MINUTE u100) ;; Base fuel cost

;; Valid vehicle statuses
(define-constant STATUS-OPERATIONAL "operational")
(define-constant STATUS-MAINTENANCE "maintenance")
(define-constant STATUS-OUT-OF-SERVICE "out-of-service")
(define-constant STATUS-IN-USE "in-use")

;; Data variables
(define-data-var next-response-id uint u1)
(define-data-var next-maintenance-id uint u1)
(define-data-var total-responses uint u0)
(define-data-var total-maintenance-cost uint u0)
(define-data-var operations-manager principal CONTRACT-OWNER)
(define-data-var system-active bool true)

;; Emergency response records
(define-map emergency-responses
  uint ;; response-id
  {
    vehicle-id: (string-ascii 32),
    requester: principal,
    emergency-type: (string-ascii 64),
    response-time: uint, ;; in minutes
    usage-duration: uint, ;; in minutes
    cost: uint,
    priority-level: uint,
    dispatch-time: uint,
    completion-time: uint,
    status: (string-ascii 32),
    patient-count: uint,
    destination: (string-ascii 128)
  }
)

;; Vehicle operational status
(define-map vehicle-status
  (string-ascii 32) ;; vehicle-id
  {
    current-status: (string-ascii 32),
    total-usage-hours: uint,
    total-fuel-cost: uint,
    last-service-date: uint,
    next-service-due: uint,
    current-location: (string-ascii 128),
    driver-assigned: (string-ascii 64),
    active-response-id: (optional uint)
  }
)

;; Maintenance records
(define-map maintenance-records
  uint ;; maintenance-id
  {
    vehicle-id: (string-ascii 32),
    maintenance-type: (string-ascii 64),
    cost: uint,
    scheduled-date: uint,
    performed-date: uint,
    performed-by: (string-ascii 128),
    description: (string-ascii 256),
    next-due: uint,
    completed: bool
  }
)

;; Operational costs tracking
(define-map operational-costs
  { vehicle-id: (string-ascii 32), period: uint }
  {
    fuel-costs: uint,
    maintenance-costs: uint,
    insurance-costs: uint,
    other-costs: uint,
    total-responses: uint,
    total-usage-hours: uint
  }
)

;; Vehicle utilization metrics
(define-map utilization-metrics
  (string-ascii 32) ;; vehicle-id
  {
    total-responses: uint,
    emergency-responses: uint,
    urgent-responses: uint,
    routine-responses: uint,
    average-response-time: uint,
    total-distance: uint,
    uptime-percentage: uint,
    last-updated: uint
  }
)

;; Driver assignments
(define-map driver-assignments
  (string-ascii 64) ;; driver-id
  {
    name: (string-ascii 128),
    license-number: (string-ascii 32),
    assigned-vehicle: (optional (string-ascii 32)),
    total-responses: uint,
    certification-level: (string-ascii 32),
    active: bool,
    last-assignment: uint
  }
)

;; Issue reports
(define-map vehicle-issues
  uint ;; issue-id
  {
    vehicle-id: (string-ascii 32),
    reporter: principal,
    issue-type: (string-ascii 64),
    description: (string-ascii 256),
    severity: uint,
    report-date: uint,
    resolved: bool,
    resolution-date: uint,
    resolution-cost: uint
  }
)

;; Authorization helpers
(define-private (is-operations-manager)
  (is-eq tx-sender (var-get operations-manager))
)

(define-private (is-system-active)
  (var-get system-active)
)

;; Input validation
(define-private (is-valid-priority (priority uint))
  (and (>= priority u1) (<= priority u3))
)

(define-private (is-valid-vehicle-status (status (string-ascii 32)))
  (or
    (is-eq status STATUS-OPERATIONAL)
    (or
      (is-eq status STATUS-MAINTENANCE)
      (or
        (is-eq status STATUS-OUT-OF-SERVICE)
        (is-eq status STATUS-IN-USE)
      )
    )
  )
)

(define-private (is-valid-response-time (time uint))
  (<= time MAX-RESPONSE-TIME)
)

(define-private (is-valid-usage-duration (duration uint))
  (<= duration MAX-USAGE-DURATION)
)

;; Get vehicle status or default
(define-private (get-vehicle-status-or-default (vehicle-id (string-ascii 32)))
  (default-to
    {
      current-status: STATUS-OPERATIONAL,
      total-usage-hours: u0,
      total-fuel-cost: u0,
      last-service-date: u0,
      next-service-due: (+ stacks-block-height MAINTENANCE-INTERVAL),
      current-location: "depot",
      driver-assigned: "",
      active-response-id: none
    }
    (map-get? vehicle-status vehicle-id)
  )
)

;; Calculate fuel cost based on usage
(define-private (calculate-fuel-cost (duration uint))
  (* duration FUEL-COST-PER-MINUTE)
)

;; Update vehicle utilization metrics
(define-private (update-utilization-metrics (vehicle-id (string-ascii 32)) (response-time uint) (priority uint))
  (let 
    (
      (current-metrics (default-to
        {
          total-responses: u0,
          emergency-responses: u0,
          urgent-responses: u0,
          routine-responses: u0,
          average-response-time: u0,
          total-distance: u0,
          uptime-percentage: u10000, ;; 100%
          last-updated: stacks-block-height
        }
        (map-get? utilization-metrics vehicle-id)
      ))
    )
    (map-set utilization-metrics vehicle-id
      (merge current-metrics
        {
          total-responses: (+ (get total-responses current-metrics) u1),
          emergency-responses: (if (is-eq priority PRIORITY-EMERGENCY)
                                 (+ (get emergency-responses current-metrics) u1)
                                 (get emergency-responses current-metrics)),
          urgent-responses: (if (is-eq priority PRIORITY-URGENT)
                              (+ (get urgent-responses current-metrics) u1)
                              (get urgent-responses current-metrics)),
          routine-responses: (if (is-eq priority PRIORITY-ROUTINE)
                               (+ (get routine-responses current-metrics) u1)
                               (get routine-responses current-metrics)),
          average-response-time: (/ (+ (* (get average-response-time current-metrics) 
                                         (get total-responses current-metrics))
                                      response-time)
                                   (+ (get total-responses current-metrics) u1)),
          last-updated: stacks-block-height
        }
      )
    )
  )
)

;; PUBLIC FUNCTIONS

;; Log emergency response
(define-public (log-emergency-response
  (vehicle-id (string-ascii 32))
  (emergency-type (string-ascii 64))
  (response-time uint)
  (usage-duration uint)
  (priority-level uint)
  (patient-count uint)
  (destination (string-ascii 128))
  )
  (let 
    (
      (response-id (var-get next-response-id))
      (requester tx-sender)
      (fuel-cost (calculate-fuel-cost usage-duration))
      (vehicle-info (get-vehicle-status-or-default vehicle-id))
    )
    ;; Validate system is active
    (asserts! (is-system-active) (err ERR-NOT-AUTHORIZED))
    
    ;; Validate inputs
    (asserts! (is-valid-priority priority-level) (err ERR-INVALID-PRIORITY))
    (asserts! (is-valid-response-time response-time) (err ERR-INVALID-INPUT))
    (asserts! (is-valid-usage-duration usage-duration) (err ERR-INVALID-INPUT))
    
    ;; Check vehicle is operational
    (asserts! (is-eq (get current-status vehicle-info) STATUS-OPERATIONAL) (err ERR-VEHICLE-NOT-OPERATIONAL))
    
    ;; Create response record
    (map-set emergency-responses response-id
      {
        vehicle-id: vehicle-id,
        requester: requester,
        emergency-type: emergency-type,
        response-time: response-time,
        usage-duration: usage-duration,
        cost: fuel-cost,
        priority-level: priority-level,
        dispatch-time: stacks-block-height,
        completion-time: (+ stacks-block-height (/ usage-duration u10)), ;; Approximate completion
        status: "completed",
        patient-count: patient-count,
        destination: destination
      }
    )
    
    ;; Update vehicle status
    (map-set vehicle-status vehicle-id
      (merge vehicle-info
        {
          total-usage-hours: (+ (get total-usage-hours vehicle-info) (/ usage-duration u60)),
          total-fuel-cost: (+ (get total-fuel-cost vehicle-info) fuel-cost),
          active-response-id: none
        }
      )
    )
    
    ;; Update utilization metrics
    (update-utilization-metrics vehicle-id response-time priority-level)
    
    ;; Update counters
    (var-set next-response-id (+ response-id u1))
    (var-set total-responses (+ (var-get total-responses) u1))
    
    (ok {
      response-id: response-id,
      vehicle-id: vehicle-id,
      fuel-cost: fuel-cost,
      total-usage-hours: (+ (get total-usage-hours vehicle-info) (/ usage-duration u60))
    })
  )
)

;; Schedule maintenance
(define-public (schedule-maintenance
  (vehicle-id (string-ascii 32))
  (maintenance-type (string-ascii 64))
  (estimated-cost uint)
  (due-in-blocks uint)
  (description (string-ascii 256))
  )
  (let 
    (
      (maintenance-id (var-get next-maintenance-id))
      (vehicle-info (get-vehicle-status-or-default vehicle-id))
    )
    ;; Validate system is active
    (asserts! (is-system-active) (err ERR-NOT-AUTHORIZED))
    
    ;; Validate inputs
    (asserts! (> (len maintenance-type) u0) (err ERR-INVALID-INPUT))
    (asserts! (> estimated-cost u0) (err ERR-INVALID-INPUT))
    
    ;; Create maintenance record
    (map-set maintenance-records maintenance-id
      {
        vehicle-id: vehicle-id,
        maintenance-type: maintenance-type,
        cost: estimated-cost,
        scheduled-date: (+ stacks-block-height due-in-blocks),
        performed-date: u0,
        performed-by: "",
        description: description,
        next-due: (+ stacks-block-height due-in-blocks MAINTENANCE-INTERVAL),
        completed: false
      }
    )
    
    ;; Update vehicle next service due
    (map-set vehicle-status vehicle-id
      (merge vehicle-info
        { next-service-due: (+ stacks-block-height due-in-blocks) }
      )
    )
    
    ;; Update maintenance counter
    (var-set next-maintenance-id (+ maintenance-id u1))
    
    (ok {
      maintenance-id: maintenance-id,
      vehicle-id: vehicle-id,
      scheduled-date: (+ stacks-block-height due-in-blocks)
    })
  )
)

;; Complete maintenance
(define-public (complete-maintenance (maintenance-id uint) (actual-cost uint) (performed-by (string-ascii 128)))
  (let 
    (
      (maintenance-record (unwrap! (map-get? maintenance-records maintenance-id) (err ERR-MAINTENANCE-NOT-FOUND)))
      (vehicle-id (get vehicle-id maintenance-record))
      (vehicle-info (get-vehicle-status-or-default vehicle-id))
    )
    ;; Only operations manager can complete maintenance
    (asserts! (is-operations-manager) (err ERR-NOT-AUTHORIZED))
    
    ;; Check maintenance not already completed
    (asserts! (not (get completed maintenance-record)) (err ERR-INVALID-INPUT))
    
    ;; Update maintenance record
    (map-set maintenance-records maintenance-id
      (merge maintenance-record
        {
          cost: actual-cost,
          performed-date: stacks-block-height,
          performed-by: performed-by,
          completed: true
        }
      )
    )
    
    ;; Update vehicle status
    (map-set vehicle-status vehicle-id
      (merge vehicle-info
        {
          current-status: STATUS-OPERATIONAL,
          last-service-date: stacks-block-height,
          next-service-due: (get next-due maintenance-record)
        }
      )
    )
    
    ;; Update total maintenance cost
    (var-set total-maintenance-cost (+ (var-get total-maintenance-cost) actual-cost))
    
    (ok {
      maintenance-id: maintenance-id,
      vehicle-id: vehicle-id,
      actual-cost: actual-cost
    })
  )
)

;; Update vehicle status
(define-public (update-vehicle-status (vehicle-id (string-ascii 32)) (new-status (string-ascii 32)))
  (let 
    (
      (vehicle-info (get-vehicle-status-or-default vehicle-id))
    )
    ;; Only operations manager can update status
    (asserts! (is-operations-manager) (err ERR-NOT-AUTHORIZED))
    
    ;; Validate new status
    (asserts! (is-valid-vehicle-status new-status) (err ERR-INVALID-STATUS))
    
    ;; Update vehicle status
    (map-set vehicle-status vehicle-id
      (merge vehicle-info { current-status: new-status })
    )
    
    (ok {
      vehicle-id: vehicle-id,
      new-status: new-status
    })
  )
)

;; Report vehicle issue
(define-public (report-vehicle-issue
  (vehicle-id (string-ascii 32))
  (issue-type (string-ascii 64))
  (description (string-ascii 256))
  (severity uint)
  )
  (let 
    (
      (issue-id (+ (var-get next-response-id) (var-get next-maintenance-id)))
      (reporter tx-sender)
    )
    ;; Validate system is active
    (asserts! (is-system-active) (err ERR-NOT-AUTHORIZED))
    
    ;; Validate inputs
    (asserts! (> (len issue-type) u0) (err ERR-INVALID-INPUT))
    (asserts! (and (>= severity u1) (<= severity u5)) (err ERR-INVALID-INPUT))
    
    ;; Create issue report
    (map-set vehicle-issues issue-id
      {
        vehicle-id: vehicle-id,
        reporter: reporter,
        issue-type: issue-type,
        description: description,
        severity: severity,
        report-date: stacks-block-height,
        resolved: false,
        resolution-date: u0,
        resolution-cost: u0
      }
    )
    
    ;; If high severity, automatically set vehicle to maintenance status
    (if (>= severity u4)
      (let ((vehicle-info (get-vehicle-status-or-default vehicle-id)))
        (map-set vehicle-status vehicle-id
          (merge vehicle-info { current-status: STATUS-MAINTENANCE })
        )
        true
      )
      true
    )
    
    (ok {
      issue-id: issue-id,
      vehicle-id: vehicle-id,
      severity: severity,
      auto-maintenance: (>= severity u4)
    })
  )
)

;; Assign driver to vehicle
(define-public (assign-driver (driver-id (string-ascii 64)) (vehicle-id (string-ascii 32)))
  (let 
    (
      (vehicle-info (get-vehicle-status-or-default vehicle-id))
    )
    ;; Only operations manager can assign drivers
    (asserts! (is-operations-manager) (err ERR-NOT-AUTHORIZED))
    
    ;; Update vehicle with driver assignment
    (map-set vehicle-status vehicle-id
      (merge vehicle-info { driver-assigned: driver-id })
    )
    
    ;; Update driver assignment
    (let 
      (
        (driver-info (default-to
          {
            name: "",
            license-number: "",
            assigned-vehicle: none,
            total-responses: u0,
            certification-level: "basic",
            active: true,
            last-assignment: u0
          }
          (map-get? driver-assignments driver-id)
        ))
      )
      (map-set driver-assignments driver-id
        (merge driver-info
          {
            assigned-vehicle: (some vehicle-id),
            last-assignment: stacks-block-height
          }
        )
      )
    )
    
    (ok {
      driver-id: driver-id,
      vehicle-id: vehicle-id
    })
  )
)

;; Set system active status (operations manager only)
(define-public (set-system-active (active bool))
  (begin
    (asserts! (is-operations-manager) (err ERR-NOT-AUTHORIZED))
    (var-set system-active active)
    (ok true)
  )
)

;; READ-ONLY FUNCTIONS

;; Get emergency response details
(define-read-only (get-response-details (response-id uint))
  (map-get? emergency-responses response-id)
)

;; Get vehicle status
(define-read-only (get-vehicle-status (vehicle-id (string-ascii 32)))
  (map-get? vehicle-status vehicle-id)
)

;; Get maintenance record
(define-read-only (get-maintenance-record (maintenance-id uint))
  (map-get? maintenance-records maintenance-id)
)

;; Get utilization metrics
(define-read-only (get-utilization-metrics (vehicle-id (string-ascii 32)))
  (map-get? utilization-metrics vehicle-id)
)

;; Get operational costs
(define-read-only (get-operational-costs (vehicle-id (string-ascii 32)) (period uint))
  (map-get? operational-costs { vehicle-id: vehicle-id, period: period })
)

;; Get driver assignment
(define-read-only (get-driver-assignment (driver-id (string-ascii 64)))
  (map-get? driver-assignments driver-id)
)

;; Get vehicle issue
(define-read-only (get-vehicle-issue (issue-id uint))
  (map-get? vehicle-issues issue-id)
)

;; Get system statistics
(define-read-only (get-system-statistics)
  {
    total-responses: (var-get total-responses),
    total-maintenance-cost: (var-get total-maintenance-cost),
    next-response-id: (var-get next-response-id),
    next-maintenance-id: (var-get next-maintenance-id),
    system-active: (var-get system-active)
  }
)

;; Calculate total operational cost for a vehicle
(define-read-only (calculate-total-cost (vehicle-id (string-ascii 32)))
  (let 
    (
      (vehicle-info (get-vehicle-status-or-default vehicle-id))
    )
    {
      fuel-costs: (get total-fuel-cost vehicle-info),
      maintenance-costs: (var-get total-maintenance-cost),
      total-cost: (+ (get total-fuel-cost vehicle-info) (var-get total-maintenance-cost))
    }
  )
)

;; Get operations manager
(define-read-only (get-operations-manager)
  (var-get operations-manager)
)

;; Check if system is active
(define-read-only (is-system-active-check)
  (var-get system-active)
)

