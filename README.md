
## Overview

PropBid is a decentralized real estate auction platform built on the Stacks blockchain using Clarity smart contracts. The platform enables transparent, trustless property auctions where buyers can place bids on real estate listings, and sellers can manage property auctions with complete transparency and immutability.

## Core Features

### Property Management
- List properties for auction with detailed information (address, size, minimum bid)
- Set auction duration and terms
- Track property ownership and status
- Cancel listings before the first bid is placed

### Bidding System
- Place bids on active property auctions
- Automatic bid validation (must exceed current highest bid)
- Bid history tracking for full transparency
- Automatic refund of previous highest bidder
- Bid increment enforcement

### Auction Finalization
- Automatic winner determination when auction ends
- Secure fund transfers between parties
- Property ownership transfer upon successful auction
- Commission handling for platform sustainability

### Security Features
- Owner-only property management controls
- Time-locked auction periods
- Automatic validation of bid amounts
- Protection against double-spending
- Immutable auction records

## Technical Architecture

### Data Structures

**Properties Map**
- Stores all property listings with unique IDs
- Tracks seller, price, size, location, and auction timing
- Maintains current highest bid and bidder information
- Records property status (active/sold/cancelled)

**Bid History Map**
- Records every bid placed on each property
- Maintains chronological order of bids
- Stores bidder address and bid amount
- Enables full auction transparency

**User Statistics Map**
- Tracks properties listed per user
- Records successful auctions won
- Monitors total bids placed
- Calculates total value transacted

### Key Functions

#### Administrative
- `initialize-contract`: Set up platform parameters
- `update-platform-fee`: Adjust commission rates
- `pause-platform`: Emergency pause mechanism

#### Property Listing
- `list-property`: Create new property auction
- `update-property-details`: Modify listing information
- `cancel-listing`: Remove property before bids

#### Bidding Operations
- `place-bid`: Submit bid on active auction
- `get-minimum-next-bid`: Calculate required bid amount
- `refund-previous-bidder`: Return funds to outbid users

#### Auction Resolution
- `finalize-auction`: Complete auction and transfer assets
- `claim-winning-bid`: Winner claims property ownership
- `distribute-funds`: Handle payment distribution

#### Query Functions
- `get-property-details`: Retrieve property information
- `get-bid-history`: View all bids on property
- `get-user-stats`: Access user activity statistics
- `is-auction-active`: Check auction status

## Usage Examples

### Listing a Property
```clarity
(contract-call? .propbid list-property 
  "123 Main Street, New York" 
  u2500  ;; 2,500 sq ft
  u500000000000  ;; 500,000 STX minimum bid
  u144  ;; 1 day auction duration
)
```

### Placing a Bid
```clarity
(contract-call? .propbid place-bid u1 u550000000000)  ;; Bid 550,000 STX on property #1
```

### Finalizing Auction
```clarity
(contract-call? .propbid finalize-auction u1)  ;; Complete auction for property #1
```

## Security Considerations

- All auctions are time-locked and cannot be modified after the first bid
- Previous bidders automatically receive refunds when outbid
- Only property owners can cancel listings (before first bid)
- Platform fees are transparently calculated and distributed
- All transactions are recorded immutably on the blockchain

## Platform Economics

- Default platform fee: 2.5% of final sale price
- Minimum bid increments enforced for fair competition
- Refund mechanism protects bidders
- Automated fund distribution upon auction completion

## Development Setup

1. Ensure Clarinet is installed
2. Clone this repository
3. Run `clarinet check` to validate contracts
4. Run tests with `clarinet test`
5. Deploy to testnet/mainnet when ready

## Testing

The platform includes comprehensive test coverage for:
- Property listing and management
- Bid placement and validation
- Auction lifecycle management
- Fund transfers and refunds
- Edge cases and error conditions

## Future Enhancements

- Multi-property portfolio auctions
- Escrow integration for additional security
- Property verification system
- Fractional ownership support
- Extended auction formats (Dutch, sealed-bid)

## License

MIT License - Open source for community benefit

## Contributing

Contributions welcome! Please submit pull requests or open issues for bugs and feature requests.
