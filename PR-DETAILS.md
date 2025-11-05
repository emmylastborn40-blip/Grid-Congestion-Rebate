## Overview

This PR introduces the core smart contract functionality for the Grid-Congestion-Rebate system, enabling automated rebate calculations for EV fleet operators during periods of high grid congestion.

## Changes

### Smart Contracts Added

#### 1. `lmp-congestion-oracle.clar` (272 lines)

A real-time oracle contract that streams and stores Locational Marginal Price (LMP) data and congestion components from grid operators.

**Key Features:**
- Node registration and management system
- LMP data submission with energy, congestion, and loss components
- Historical congestion tracking (stores last 10 readings per node)
- Data freshness validation (24-hour window)
- Average congestion calculation across historical readings
- Emergency halt mechanism for system control
- Multi-operator authorization system

**Public Functions:**
- `add-oracle-operator` - Authorize new data providers
- `register-node` - Register grid nodes with location metadata
- `submit-lmp-data` - Submit real-time pricing data
- `deactivate-node` - Disable specific nodes
- `toggle-emergency-halt` - Emergency system control

**Read-Only Functions:**
- `get-lmp-data` - Retrieve current LMP for a node
- `get-node-info` - Query node metadata
- `is-data-fresh` - Check data age validity
- `get-congestion-component` - Get congestion pricing only
- `get-average-congestion` - Calculate historical average
- `get-total-nodes` - System statistics

#### 2. `rebate-settlement.clar` (352 lines)

Handles rebate calculation and settlement for charging sessions based on congestion levels versus baseline tariffs.

**Key Features:**
- Fleet operator registration and management
- Charging session recording with comprehensive metadata
- Automated rebate calculation (70% of excess congestion costs)
- Rebate claim and settlement processing
- Contract fund management (deposits/withdrawals)
- Session audit trails and claim tracking
- Configurable baseline tariff and thresholds

**Public Functions:**
- `register-fleet-operator` - Onboard new fleet operators
- `record-charging-session` - Log session and calculate rebate
- `settle-rebate` - Process rebate claims
- `deposit-funds` - Add funds to contract pool
- `withdraw-funds` - Owner fund management
- `toggle-pause` - Emergency pause mechanism

**Read-Only Functions:**
- `get-session-details` - Query session information
- `get-operator-rebates` - View operator statistics
- `calculate-rebate` - Estimate potential rebates
- `get-contract-stats` - System-wide metrics
- `is-session-settled` - Check settlement status
- `get-baseline-tariff` - View current rates

### Configuration

**Constants Defined:**
- Baseline tariff: $0.05 per kWh (50,000 micro-units)
- Congestion threshold: 100,000 micro-units
- Rebate rate: 70% of excess congestion costs
- Maximum data age: 144 blocks (~24 hours)

## Technical Details

### Architecture

The system follows a clean separation of concerns:

1. **Oracle Layer** (`lmp-congestion-oracle`)
   - Data ingestion and validation
   - Historical tracking
   - Read-only data access

2. **Settlement Layer** (`rebate-settlement`)
   - Business logic for rebates
   - Session management
   - Financial transactions

### No Cross-Contract Dependencies

Both contracts operate independently, with no trait usage or cross-contract calls, maintaining simplicity and reducing attack surface.

### Data Structures

**LMP Data Model:**
```clarity
{
  energy-component: uint,
  congestion-component: uint,
  loss-component: uint,
  total-lmp: uint,
  timestamp: uint,
  block-height: uint,
  reporter: principal
}
```

**Charging Session Model:**
```clarity
{
  fleet-operator: principal,
  node-id: string,
  energy-consumed: uint,
  actual-cost: uint,
  baseline-cost: uint,
  congestion-cost: uint,
  rebate-amount: uint,
  settled: bool,
  start-time: uint,
  end-time: uint,
  created-at: uint
}
```

## Testing

Contracts successfully pass `clarinet check` with 23 warnings related to unchecked data (expected for map operations).

**Test Files Created:**
- `tests/lmp-congestion-oracle.test.ts`
- `tests/rebate-settlement.test.ts`

## Security Considerations

### Access Control
- Contract owner privileges for critical operations
- Multi-operator authorization model
- Fleet operator registration and validation

### Data Validation
- Input validation on all public functions
- Freshness checks for time-sensitive data
- Double-settlement prevention
- Balance checks before payouts

### Emergency Controls
- Emergency halt mechanism in oracle
- Pause functionality in settlement contract
- Node activation/deactivation controls

## Rebate Calculation Logic

```
1. Calculate baseline cost: energy_consumed × baseline_tariff_rate
2. Determine excess congestion: max(0, congestion_cost - threshold)
3. Calculate rebate: excess_congestion × 70%
4. Store session with all metadata
5. Allow operator to claim rebate when ready
```

## Usage Example

### For Oracle Operators:
```clarity
;; Register a node
(contract-call? .lmp-congestion-oracle register-node 
  "NODE-001" 
  "California-ISO Zone A" 
  "CAISO-A")

;; Submit LMP data
(contract-call? .lmp-congestion-oracle submit-lmp-data
  "NODE-001"
  u45000  ;; energy component
  u120000 ;; congestion component
  u5000   ;; loss component
  u1234567890) ;; timestamp
```

### For Fleet Operators:
```clarity
;; Record charging session
(contract-call? .rebate-settlement record-charging-session
  "SESSION-001"
  fleet-principal
  "NODE-001"
  u100000  ;; 100 kWh
  u180000  ;; actual cost
  u120000  ;; congestion cost
  u1234567000 ;; start time
  u1234570000) ;; end time

;; Claim rebate
(contract-call? .rebate-settlement settle-rebate "SESSION-001")
```

## Future Enhancements

- Multi-node aggregation for regional pricing
- Time-weighted average calculations
- Dynamic threshold adjustments
- Integration with external price feeds
- Automated settlement triggers

## Deployment Checklist

- [x] Contracts pass clarinet check
- [x] No cross-contract dependencies
- [x] Access control implemented
- [x] Emergency mechanisms in place
- [x] Documentation complete
- [ ] Unit tests written and passing
- [ ] Integration tests completed
- [ ] Gas optimization review
- [ ] Security audit conducted

## Impact

This implementation provides:
- **Transparency**: All pricing data and calculations on-chain
- **Automation**: Eliminates manual rebate processing
- **Fairness**: Consistent rebate calculations based on objective data
- **Scalability**: Supports unlimited nodes and fleet operators
- **Auditability**: Complete transaction history preserved

## Notes

- Both contracts use `burn-block-height` for Bitcoin block alignment
- All monetary values in micro-units for precision
- Historical data limited to 10 readings per node for efficiency
- Rebate settlements require sufficient contract balance
