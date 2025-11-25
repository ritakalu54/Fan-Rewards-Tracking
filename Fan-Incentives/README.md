# Artist Fan Engagement Rewards System

A blockchain-based platform built on Stacks that enables artists to create incentivized campaigns where fans earn STX tokens for completing verified engagement activities such as social media interactions, streaming milestones, and event participation.

## Overview

This smart contract provides a decentralized system for artists to reward their fans for various forms of engagement. Artists can create campaigns with specific budgets and reward structures, while fans complete activities and receive STX tokens as compensation.

## Key Features

- Artist and fan registration system
- Campaign creation with customizable parameters
- Automatic and manual verification workflows
- STX token-based rewards distribution
- Platform commission system
- Campaign budget management and refunds
- Reputation scoring for fans
- Activity proof submission and approval

## Contract Architecture

### Core Data Structures

**Artists Map**
- Stores artist profiles including name, genre, verification status
- Tracks total campaigns created and rewards distributed
- Records registration block height

**Fans Map**
- Stores fan profiles with unique handles
- Tracks completed activities and earned tokens
- Maintains reputation scores

**Campaigns Map**
- Campaign configuration and status
- Budget tracking and remaining funds
- Activity type and reward amounts
- Duration and participation limits

**Participations Map**
- Fan engagement tracking per campaign
- Submission counts and rewards earned
- Verification status

**Activity Proofs Map**
- Proof hash storage for manual verification
- Approval status tracking
- Verification block timestamps

## Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (u100)`: Access denied
- `ERR-ARTIST-NOT-FOUND (u101)`: Artist profile does not exist
- `ERR-CAMPAIGN-NOT-FOUND (u102)`: Campaign does not exist
- `ERR-CAMPAIGN-EXPIRED (u103)`: Campaign has ended
- `ERR-CAMPAIGN-INACTIVE (u104)`: Campaign is not active
- `ERR-INSUFFICIENT-FUNDS (u105)`: Insufficient campaign budget
- `ERR-ALREADY-CLAIMED (u106)`: Reward already claimed
- `ERR-INVALID-ENGAGEMENT (u107)`: Invalid engagement type
- `ERR-INVALID-AMOUNT (u108)`: Invalid amount specified
- `ERR-CAMPAIGN-EXISTS (u109)`: Campaign already exists
- `ERR-INVALID-DURATION (u110)`: Invalid campaign duration
- `ERR-FAN-NOT-FOUND (u111)`: Fan profile does not exist
- `ERR-PROFILE-EXISTS (u112)`: Profile already exists
- `ERR-VERIFICATION-FAILED (u113)`: Verification failed
- `ERR-INVALID-INPUT (u114)`: Invalid input parameter

### Configuration Limits
- Maximum campaign duration: 8,760 blocks
- Minimum campaign duration: 24 blocks
- Maximum reward amount: 1,000,000 STX
- Minimum reward amount: 1 STX
- Maximum campaign ID: 1,000,000
- Maximum submissions per campaign: 1,000

## Public Functions

### User Registration

**register-artist**
```clarity
(register-artist (artist-name (string-ascii 64)) (artist-genre (string-ascii 32)))
```
Registers a new artist on the platform. Artists must provide a name and genre.

**register-fan**
```clarity
(register-fan (fan-handle (string-ascii 32)))
```
Registers a new fan with a unique handle.

### Campaign Management

**create-campaign**
```clarity
(create-campaign 
    (campaign-title (string-ascii 128))
    (campaign-description (string-ascii 256))
    (engagement-type (string-ascii 32))
    (reward-amount uint)
    (duration-blocks uint)
    (max-participations uint)
    (requires-verification bool))
```
Creates a new engagement campaign. Requires:
- Campaign title and description
- Type of engagement activity
- Reward amount per activity
- Campaign duration in blocks
- Maximum number of participations
- Manual verification flag

The function automatically calculates and collects the total budget plus platform commission fee.

**close-campaign**
```clarity
(close-campaign (campaign-id uint))
```
Deactivates a campaign and refunds remaining budget to the artist.

### Fan Engagement

**submit-activity**
```clarity
(submit-activity (campaign-id uint) (proof-hash (buff 32)))
```
Submits an engagement activity for a campaign. Fans provide a proof hash for verification. For campaigns with automatic verification, rewards are distributed immediately. For manual verification campaigns, submission enters pending state.

**approve-activity**
```clarity
(approve-activity (fan-wallet principal) (campaign-id uint) (submission-index uint))
```
Artists approve manually submitted activities and trigger reward distribution. Only the campaign creator can approve activities.

### Administrative Functions

**verify-artist**
```clarity
(verify-artist (artist-wallet principal))
```
Platform administrator marks an artist as verified.

**set-commission**
```clarity
(set-commission (new-percentage uint))
```
Updates the platform commission percentage (maximum 20%).

**withdraw-revenue**
```clarity
(withdraw-revenue)
```
Platform administrator withdraws accumulated commission fees.

## Read-Only Functions

**get-artist**
```clarity
(get-artist (artist-wallet principal))
```
Returns artist profile data.

**get-fan**
```clarity
(get-fan (fan-wallet principal))
```
Returns fan profile data.

**get-campaign**
```clarity
(get-campaign (campaign-id uint))
```
Returns campaign configuration and current state.

**get-participation**
```clarity
(get-participation (fan-wallet principal) (campaign-id uint))
```
Returns fan's participation record for a specific campaign.

**get-proof-status**
```clarity
(get-proof-status (fan-wallet principal) (campaign-id uint) (submission-index uint))
```
Returns activity proof verification status.

**get-platform-stats**
```clarity
(get-platform-stats)
```
Returns aggregated platform statistics including total artists, fans, campaigns, commission rate, and revenue.

**is-campaign-active**
```clarity
(is-campaign-active (campaign-id uint))
```
Checks if a campaign is currently active and accepting submissions.

**get-time-remaining**
```clarity
(get-time-remaining (campaign-id uint))
```
Calculates blocks remaining until campaign expiration.

## Usage Flow

### For Artists

1. Register as an artist using `register-artist`
2. Create a campaign with `create-campaign` by specifying:
   - Campaign details and engagement type
   - Reward amount and participation limits
   - Whether manual verification is required
3. Fund the campaign (automatic during creation)
4. If using manual verification, approve fan submissions with `approve-activity`
5. Close campaign when finished using `close-campaign` to retrieve remaining funds

### For Fans

1. Register as a fan using `register-fan`
2. Browse active campaigns
3. Complete engagement activities
4. Submit proof using `submit-activity`
5. Receive rewards (immediate for automatic verification, pending for manual)
6. Build reputation through successful participations

## Economic Model

### Commission Structure
- Default platform commission: 5%
- Maximum commission cap: 20%
- Commission calculated on total campaign budget
- Artists pay commission upfront during campaign creation

### Budget Management
- Total budget locked at campaign creation
- Remaining budget tracked per campaign
- Unused funds refundable when campaign closes
- Per-activity rewards distributed from locked budget

### Reputation System
- Fans start with reputation score of 100
- Score increases by 1 for each completed activity
- Can be used for future features like priority access or bonus rewards

## Security Features

- Input validation on all parameters
- Principal validation to prevent zero address
- Campaign ID and submission index bounds checking
- Proof hash validation
- Authorization checks for campaign management
- Double-claim prevention
- Budget sufficiency verification
- Expiration enforcement