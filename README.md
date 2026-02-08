## Overview

ShipSafe is a decentralized shipping insurance platform built on the Stacks blockchain using Clarity smart contracts. It provides automatic compensation for late package deliveries, eliminating the need for manual claims processing and disputes.

## How It Works

1. **Create Insurance Policy**: Shippers or customers purchase insurance policies for their shipments by specifying:
   - Expected delivery date
   - Insurance premium amount
   - Compensation amount for late delivery
   - Shipment tracking details

2. **Automatic Verification**: When the delivery date passes, the contract can be updated with actual delivery status.

3. **Instant Payout**: If a shipment arrives late, the insured party automatically receives their compensation from the contract's insurance pool.

4. **Insurance Pool Management**: The contract maintains a pool funded by premiums that covers late delivery payouts.

## Features

- **Create Insurance Policies**: Register new shipments with insurance coverage
- **Update Delivery Status**: Mark shipments as delivered (on-time or late)
- **Automatic Payouts**: Instant compensation for late deliveries
- **Premium Collection**: Build an insurance pool from collected premiums
- **Policy Management**: Track all active and completed policies
- **Withdrawal System**: Insurance provider can withdraw excess funds
- **Transparent Tracking**: All policies and payouts are recorded on-chain

## Smart Contract Functions

### Public Functions

- `create-policy`: Create a new insurance policy for a shipment
- `update-delivery-status`: Update the delivery status of a shipment
- `claim-payout`: Claim compensation for a late delivery
- `fund-pool`: Add funds to the insurance pool
- `withdraw-from-pool`: Withdraw excess funds (admin only)
- `cancel-policy`: Cancel a policy before delivery date (with conditions)

### Read-Only Functions

- `get-policy`: Get details of a specific policy
- `get-pool-balance`: Check current insurance pool balance
- `get-policy-count`: Get total number of policies created
- `is-policy-active`: Check if a policy is still active

## Technical Details

- **Language**: Clarity
- **Blockchain**: Stacks
- **Token**: STX (Stacks tokens)
- **Data Storage**: On-chain map structures

## Setup and Deployment

### Prerequisites

- Clarinet CLI installed
- Node.js and npm

### Installation

```bash
# Clone or navigate to project
cd shipsafe

# Check contracts
clarinet check

# Run tests
npm test
```

### Contract Deployment

```bash
# Deploy to devnet
clarinet integrate

# Deploy to testnet
clarinet deploy --testnet
```

## Usage Example

```clarity
;; Create a policy with 10 STX premium for 50 STX coverage
(contract-call? .shipsafe create-policy 
    u1234567890  ;; Expected delivery block height
    u10000000    ;; Premium (10 STX in micro-STX)
    u50000000    ;; Coverage amount (50 STX)
    "TRACK123456")

;; Update delivery status (late delivery)
(contract-call? .shipsafe update-delivery-status u1 true)

;; Claim payout
(contract-call? .shipsafe claim-payout u1)
```

## Security Considerations

- Only the contract owner can withdraw from the pool
- Policies cannot be modified after creation
- Delivery status can only be updated once
- Claims can only be made for verified late deliveries
- All fund transfers are protected by Clarity's built-in safety checks

## License

MIT License

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues.

## Contact

For questions or support, please open an issue in the repository.
