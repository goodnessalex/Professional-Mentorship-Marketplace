# Professional Mentorship Marketplace Smart Contract

A decentralized platform built on Stacks blockchain that connects mentors and mentees with secure escrow payments, session management, and a transparent review system.

## Overview

This Clarity smart contract enables professionals to offer mentorship services, mentees to book and pay for sessions securely, and both parties to maintain verifiable reputation through an on-chain review system.

## Core Features

### 🎓 Mentor Registration
- Register as a mentor with customizable hourly rates
- Set expertise areas and detailed bio
- Toggle availability status
- Update profile anytime

### 📅 Session Management
- **Book Sessions**: Mentees select mentors and duration
- **Escrow Protection**: Funds held securely until completion
- **Session Completion**: Mentors mark sessions as complete
- **Payment Release**: Mentees release payment after satisfaction
- **Cancellation**: Either party can cancel active sessions with automatic refunds

### 💰 Payment System
- Automatic escrow on booking
- Platform fee: 5% (adjustable by admin, max 20%)
- Mentor receives 95% of session fee
- Instant payment release upon confirmation

### ⭐ Review System
- 1-5 star ratings
- Written feedback (up to 500 characters)
- Automatic average rating calculation
- Public review history
- Only reviewable after payment release

## Contract Functions

### For Mentors

#### `register-mentor`
```clarity
(register-mentor (hourly-rate uint) (expertise (string-ascii 100)) (bio (string-utf8 500)))
```
Register as a mentor on the platform.

#### `update-mentor-profile`
```clarity
(update-mentor-profile (hourly-rate uint) (expertise (string-ascii 100)) (bio (string-utf8 500)))
```
Update your mentor profile details.

#### `toggle-mentor-status`
```clarity
(toggle-mentor-status)
```
Switch between active/inactive status.

#### `complete-session`
```clarity
(complete-session (session-id uint))
```
Mark a session as completed (mentor only).

### For Mentees

#### `book-session`
```clarity
(book-session (mentor principal) (duration-hours uint))
```
Book a mentorship session with automatic payment to escrow.

#### `release-payment`
```clarity
(release-payment (session-id uint))
```
Release escrowed funds to mentor after successful session.

#### `leave-review`
```clarity
(leave-review (session-id uint) (rating uint) (comment (string-utf8 500)))
```
Leave a rating (1-5) and comment for a completed session.

### For Both Parties

#### `cancel-session`
```clarity
(cancel-session (session-id uint))
```
Cancel an active session with automatic refund to mentee.

### Read-Only Functions

- `get-mentor`: Retrieve mentor profile
- `get-session`: Get session details
- `get-review`: Fetch review information
- `get-mentee-sessions`: List all mentee's sessions
- `get-mentor-sessions`: List all mentor's sessions
- `get-mentor-reviews`: Get all reviews for a mentor
- `get-platform-fee-percent`: Current platform fee
- `calculate-platform-fee`: Calculate fee for an amount

### Admin Functions

#### `set-platform-fee`
```clarity
(set-platform-fee (new-fee uint))
```
Update platform fee percentage (max 20%).

#### `emergency-withdraw`
```clarity
(emergency-withdraw (session-id uint))
```
Emergency withdrawal for disputed funds after 1000 blocks (~1 week).

## Data Structures

### Mentor Profile
```clarity
{
  hourly-rate: uint,
  expertise: string-ascii 100,
  bio: string-utf8 500,
  total-sessions: uint,
  average-rating: uint,
  total-earned: uint,
  is-active: bool
}
```

### Session
```clarity
{
  mentor: principal,
  mentee: principal,
  amount: uint,
  duration-hours: uint,
  status: string-ascii 20,  // "active", "completed", "cancelled"
  created-at: uint,
  completed-at: optional uint,
  escrow-released: bool
}
```

### Review
```clarity
{
  session-id: uint,
  reviewer: principal,
  rating: uint,  // 1-5
  comment: string-utf8 500,
  created-at: uint
}
```

## Error Codes

| Code | Description |
|------|-------------|
| u100 | Owner only operation |
| u101 | Record not found |
| u102 | Unauthorized access |
| u103 | Invalid amount |
| u104 | Already exists |
| u105 | Session not active |
| u106 | Session not completed |
| u107 | Already reviewed |
| u108 | Invalid rating (must be 1-5) |
| u109 | Insufficient balance |
| u110 | Session already completed |

## Security Features

- ✅ **Escrow Protection**: Funds held securely until both parties agree
- ✅ **Role-Based Access**: Functions restricted to authorized users
- ✅ **Dispute Resolution**: Emergency withdrawal after cooling period
- ✅ **Input Validation**: All inputs validated before execution
- ✅ **Reentrancy Protection**: Proper state updates before transfers
- ✅ **Payment Atomicity**: All-or-nothing payment operations

## Usage Flow

1. **Mentor Setup**: Register → Set profile → Activate status
2. **Booking**: Mentee books session → Funds locked in escrow
3. **Session**: Mentor and mentee conduct session
4. **Completion**: Mentor marks complete → Mentee releases payment
5. **Review**: Mentee leaves rating and feedback
6. **Reputation**: Average rating automatically updated

## Limitations

- Maximum 100 sessions per user (upgradable)
- Maximum 100 reviews per mentor (upgradable)
- 1000-block dispute period for emergency withdrawals
- Platform fee capped at 20%
