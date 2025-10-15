# Village Ambulance Fund (AmbuFund) 🚑

A decentralized community funding system for collective ownership and management of emergency ambulance services. This project enables villages and communities to pool resources, purchase ambulances, and manage emergency medical transportation through blockchain-based governance.

## Overview

The Village Ambulance Fund system consists of two main smart contracts:

1. **ambulance-fund.clar** - Core funding contract for contributions, vehicle purchases, and ownership management
2. **ambulance-operations.clar** - Operations contract for ambulance usage, maintenance scheduling, and cost management

## Features

### Core Funding Features
- **Community Contributions**: Residents can contribute STX tokens to the ambulance fund
- **Vehicle Purchases**: Collective decision-making for ambulance procurement
- **Ownership Shares**: Proportional ownership based on contribution amounts
- **Fund Management**: Transparent tracking of all fund movements and balances
- **Emergency Access**: Immediate fund availability for critical ambulance purchases

### Operational Management Features
- **Usage Tracking**: Log all ambulance deployments and usage statistics
- **Maintenance Scheduling**: Track service schedules and repair costs
- **Cost Distribution**: Fair allocation of operational costs among contributors
- **Emergency Response**: Priority system for emergency vs. non-emergency usage
- **Performance Metrics**: Comprehensive reporting on ambulance service effectiveness

## Smart Contract Architecture

### Ambulance Fund Contract

The main funding contract manages:
- **Contribution Pool**: Collective STX contributions from community members
- **Ownership Registry**: Track contributor shares and voting power
- **Vehicle Procurement**: Funding for ambulance purchases and equipment
- **Governance System**: Community voting on fund usage and policies
- **Emergency Funds**: Reserved funds for urgent purchases and repairs

### Ambulance Operations Contract

The operations contract handles:
- **Usage Logging**: Record all ambulance deployments and trips
- **Maintenance Management**: Schedule and track vehicle maintenance
- **Cost Accounting**: Transparent tracking of operational expenses
- **Performance Analytics**: Service metrics and response time tracking
- **Resource Allocation**: Fair distribution of ambulance availability

## Data Structures

### Community Contributor
```clarity
{
  total-contributed: uint,
  ownership-percentage: uint,
  voting-power: uint,
  last-contribution: uint,
  contribution-count: uint,
  member-since: uint
}
```

### Ambulance Vehicle
```clarity
{
  vehicle-id: (string-ascii 32),
  purchase-cost: uint,
  purchase-date: uint,
  current-status: (string-ascii 32),
  total-usage-hours: uint,
  last-maintenance: uint,
  next-maintenance-due: uint
}
```

### Emergency Response
```clarity
{
  response-id: uint,
  requester: principal,
  emergency-type: (string-ascii 64),
  response-time: uint,
  usage-duration: uint,
  cost: uint,
  priority-level: uint
}
```

### Maintenance Record
```clarity
{
  maintenance-id: uint,
  vehicle-id: (string-ascii 32),
  maintenance-type: (string-ascii 64),
  cost: uint,
  performed-date: uint,
  next-due: uint,
  performed-by: (string-ascii 128)
}
```

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (for testing)
- Stacks Wallet for mainnet deployment

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd AmbuFund
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

### Usage Examples

#### Contributing to the Fund
```clarity
(contract-call? .ambulance-fund contribute-to-fund u1000000) ;; Contribute 1 STX
```

#### Proposing Vehicle Purchase
```clarity
(contract-call? .ambulance-fund propose-vehicle-purchase 
  "AMBU-001" 
  u50000000  ;; 50 STX for ambulance
  "Ford Transit Ambulance - Fully Equipped"
)
```

#### Logging Emergency Response
```clarity
(contract-call? .ambulance-operations log-emergency-response
  "AMBU-001"
  "Medical Emergency" 
  u5  ;; 5 minute response time
  u45 ;; 45 minute usage
  u3  ;; High priority
)
```

#### Scheduling Maintenance
```clarity
(contract-call? .ambulance-operations schedule-maintenance
  "AMBU-001"
  "Routine Service"
  u500000  ;; 0.5 STX cost
  u2160    ;; Due in 2160 blocks (~15 days)
)
```

## Contract Functions

### Ambulance Fund Functions

#### Public Functions
- `contribute-to-fund`: Add STX to the community ambulance fund
- `propose-vehicle-purchase`: Propose buying a new ambulance
- `vote-on-proposal`: Vote on pending vehicle purchase proposals
- `purchase-vehicle`: Execute approved vehicle purchase
- `withdraw-contribution`: Withdraw contribution (with conditions)
- `emergency-fund-release`: Admin function for emergency fund access

#### Read-Only Functions
- `get-contributor-info`: Get contributor details and ownership share
- `get-fund-balance`: Get current total fund balance
- `get-vehicle-info`: Get details about a specific ambulance
- `get-proposal-details`: Get information about purchase proposals
- `get-fund-statistics`: Get comprehensive fund statistics
- `calculate-ownership-share`: Calculate ownership percentage for contributor

### Ambulance Operations Functions

#### Public Functions
- `log-emergency-response`: Record ambulance usage for emergencies
- `schedule-maintenance`: Plan upcoming vehicle maintenance
- `complete-maintenance`: Mark maintenance as completed
- `update-vehicle-status`: Change ambulance operational status
- `pay-operational-costs`: Distribute operational expenses
- `report-vehicle-issue`: Log vehicle problems or breakdowns

#### Read-Only Functions
- `get-response-history`: Get emergency response records
- `get-maintenance-schedule`: Get upcoming maintenance for vehicles
- `get-vehicle-utilization`: Get usage statistics for ambulances
- `get-operational-costs`: Get breakdown of operational expenses
- `get-performance-metrics`: Get service performance statistics
- `calculate-cost-per-contributor`: Calculate fair cost distribution

## Governance Model

### Contribution-Based Voting
- **Voting Power**: Proportional to STX contributions
- **Proposal Threshold**: Minimum 5% fund ownership to propose
- **Approval Threshold**: 60% of voting power required for approval
- **Voting Period**: 7 days (1,008 blocks) for each proposal

### Emergency Procedures
- **Emergency Override**: Village head can approve emergency purchases
- **Emergency Fund**: 20% of total fund reserved for emergencies
- **Rapid Response**: Emergency vehicle purchases can bypass normal voting

## Economic Model

### Fund Allocation
- **Vehicle Purchase**: 70% of funds for ambulance acquisition
- **Operational Reserve**: 20% for ongoing operational costs
- **Emergency Fund**: 10% for urgent needs and repairs

### Cost Distribution
- **Maintenance Costs**: Shared proportionally among all contributors
- **Operational Costs**: Split based on usage and contribution levels
- **Insurance**: Annual costs distributed equally among active contributors

## Service Categories

### Emergency Services
- **Life-Threatening Emergencies**: Highest priority, immediate response
- **Urgent Medical Transport**: Second priority, rapid response
- **Non-Emergency Transport**: Scheduled, lower priority

### Maintenance Types
- **Routine Service**: Regular maintenance and inspections
- **Repair Work**: Fix breakdowns and mechanical issues
- **Equipment Updates**: Medical equipment maintenance and upgrades
- **Safety Inspections**: Regulatory compliance checks

## Performance Metrics

### Response Metrics
- **Average Response Time**: Track emergency response speed
- **Service Availability**: Ambulance uptime and availability
- **Coverage Area**: Geographic reach and service area
- **Success Rate**: Successful emergency responses

### Financial Metrics
- **Cost per Response**: Financial efficiency of operations
- **Fund Utilization**: How effectively funds are used
- **Maintenance Ratio**: Maintenance costs vs. total operational costs
- **ROI for Contributors**: Value delivered to fund contributors

## Security Features

- **Multi-signature Controls**: Major decisions require multiple approvals
- **Contribution Limits**: Maximum contribution caps to prevent centralization
- **Withdrawal Restrictions**: Time locks and conditions for fund withdrawals
- **Emergency Overrides**: Secure emergency access for critical situations
- **Audit Trail**: Complete transparency of all fund movements

## Community Benefits

### Healthcare Access
- **Reduced Response Times**: Faster emergency medical response
- **Cost Savings**: Shared costs reduce individual healthcare expenses
- **24/7 Availability**: Round-the-clock emergency medical transport
- **Professional Service**: Trained medical personnel and proper equipment

### Economic Impact
- **Collective Ownership**: Community asset building and wealth creation
- **Job Creation**: Employment for drivers, medics, and maintenance staff
- **Healthcare Infrastructure**: Improved medical service accessibility
- **Community Resilience**: Better preparedness for medical emergencies

## Testing

The project includes comprehensive tests for both contracts:

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/ambulance-fund_test.ts
```

## Deployment

### Local Development
```bash
clarinet integrate
```

### Testnet Deployment
1. Update `settings/Testnet.toml` with your configuration
2. Deploy using Clarinet or Hiro Platform

### Mainnet Deployment
1. Update `settings/Mainnet.toml` with production configuration
2. Deploy using Clarinet or Hiro Platform

## Real-World Integration

### Healthcare Partnerships
- **Hospital Networks**: Direct partnerships with regional hospitals
- **Medical Personnel**: Trained EMT and paramedic staffing
- **Equipment Suppliers**: Relationships with medical equipment providers
- **Insurance Partners**: Coverage coordination with healthcare insurers

### Technology Integration
- **GPS Tracking**: Real-time ambulance location and routing
- **Communication Systems**: Radio and cellular communication equipment
- **Medical Equipment**: Advanced life support and diagnostic equipment
- **Mobile Health Records**: Secure patient data management during transport

## Compliance & Legal

### Regulatory Compliance
- **Medical Transport Licensing**: Proper licensing for emergency medical services
- **Vehicle Certification**: DOT and medical equipment certifications
- **Personnel Certification**: Licensed medical personnel requirements
- **Insurance Coverage**: Comprehensive liability and vehicle insurance

### Legal Framework
- **Community Agreements**: Legal structures for collective ownership
- **Service Agreements**: Terms of service for ambulance usage
- **Privacy Protection**: Patient privacy and HIPAA compliance
- **Liability Management**: Clear liability frameworks for all parties

## Expansion Opportunities

### Service Expansion
- **Multi-Vehicle Fleet**: Scale to multiple ambulances per community
- **Inter-Village Cooperation**: Regional networks of village ambulance funds
- **Specialized Vehicles**: Different vehicle types for specific needs
- **Mobile Clinics**: Expand to mobile healthcare delivery services

### Technology Enhancement
- **Telemedicine Integration**: Remote medical consultation capabilities
- **Predictive Maintenance**: AI-driven maintenance scheduling
- **Route Optimization**: Smart routing for faster response times
- **Data Analytics**: Advanced analytics for service optimization

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions and support:
- Email: support@ambufund.community
- Documentation: https://docs.ambufund.community  
- Community Forum: https://forum.ambufund.community

## Acknowledgments

- Village healthcare workers and emergency responders
- Community leaders supporting healthcare access initiatives
- Healthcare technology providers enabling rural medical services

---

Built with ❤️ for stronger, healthier communities worldwide.