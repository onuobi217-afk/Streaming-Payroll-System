# Streaming Payroll System

A blockchain-based payroll system that enables real-time, per-second salary streaming with instant withdrawals and automated tax withholding.

## Overview

The Streaming Payroll System revolutionizes traditional payroll by allowing employees to access their earned wages in real-time, eliminating the wait for bi-weekly or monthly paychecks. The system calculates and streams salary continuously, enabling employees to withdraw their accrued balance at any moment while automatically handling tax deductions.

## Key Features

### Real-Time Salary Streaming
- **Per-Second Accrual**: Salary is calculated and accrued every second an employee works
- **Configurable Rates**: Set custom hourly or annual salary rates that convert to per-second streaming
- **Scheduled Periods**: Define employment start and end dates for automatic stream management

### Instant Withdrawals
- **On-Demand Access**: Employees can withdraw their accrued balance anytime without waiting for pay periods
- **Automated Tax Deductions**: Tax withholding is calculated and applied automatically on withdrawal
- **Balance Tracking**: Real-time visibility into available balance and total earnings

### Tax Compliance
- **Automatic Withholding**: Configurable tax rates applied to all withdrawals
- **Transparent Calculations**: Clear breakdown of gross pay, taxes withheld, and net payment
- **Audit Trail**: Complete transaction history for compliance and reporting

## Smart Contracts

### stream-scheduler
Manages the configuration and lifecycle of salary streams for employees.

**Core Functionality:**
- Create and configure salary streams with start/end dates
- Calculate per-second salary rates from annual or hourly compensation
- Track active employment periods
- Query stream status and accrued balances

### withdrawal-vault
Handles employee withdrawals and tax withholding calculations.

**Core Functionality:**
- Process instant withdrawal requests
- Calculate and deduct applicable taxes
- Maintain withdrawal history
- Track total taxes withheld per employee

## Use Cases

### For Employers
- Attract talent with modern compensation methods
- Reduce administrative overhead of traditional payroll cycles
- Improve cash flow management with continuous disbursement
- Maintain automatic tax compliance

### For Employees
- Access earned wages immediately without waiting
- Better manage personal finances with real-time income
- No more living paycheck-to-paycheck
- Transparent view of earnings and deductions

## Technical Architecture

The system is built on Clarity smart contracts deployed on the Stacks blockchain, ensuring:
- **Immutability**: Employment agreements and payment history cannot be altered
- **Transparency**: All transactions are publicly verifiable
- **Security**: Cryptographic guarantees protect funds and calculations
- **Decentralization**: No single point of failure or control

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for deployment
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone https://github.com/onuobi217-afk/Streaming-Payroll-System.git

# Navigate to project directory
cd Streaming-Payroll-System

# Install dependencies
npm install

# Run tests
clarinet test

# Check contract syntax
clarinet check
```

### Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Contract Interaction Examples

### Setting Up a Salary Stream

```clarity
;; Configure an employee with $50,000 annual salary
(contract-call? .stream-scheduler create-stream
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  u50000
  u1704067200  ;; Start date: Jan 1, 2024
  u1735689600) ;; End date: Dec 31, 2024
```

### Withdrawing Accrued Salary

```clarity
;; Employee withdraws available balance
(contract-call? .withdrawal-vault withdraw-balance)
```

## Security Considerations

- All monetary calculations use integer arithmetic to avoid rounding errors
- Access controls ensure only authorized parties can modify streams
- Tax rates are configurable by contract owner/administrator
- Withdrawal limits can be implemented for additional safety

## Roadmap

- [ ] Multi-currency support
- [ ] Integration with traditional banking systems
- [ ] Mobile app for employee self-service
- [ ] Advanced tax jurisdiction handling
- [ ] Bonus and commission streaming
- [ ] Benefits deduction integration

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.

## License

MIT License - see LICENSE file for details

## Support

For questions or support, please open an issue on GitHub or contact the development team.

---

**Built with Clarity on Stacks Blockchain**
