# Course-Hoarder-Certification-Delay

A blockchain-based system designed to track and analyze online learning behavior, specifically focusing on the gap between course purchases and actual completion rates.

## Overview

Course-Hoarder-Certification-Delay is a smart contract platform built on the Stacks blockchain using Clarity. The system provides transparent tracking of online course engagement patterns, helping identify the common phenomenon where learners purchase multiple courses but complete very few of them.

## Problem Statement

The modern online learning landscape suffers from a significant engagement problem:
- Learners purchase courses impulsively, especially during discount periods
- Actual course completion rates remain extremely low
- There's a disconnect between purchase intent and learning commitment
- Platforms lack transparent metrics to track meaningful engagement

## Solution

This project implements two complementary smart contracts:

### 1. Syllabus-Skim-Detector
Monitors and validates actual course progress by confirming that users have completed at least 3% of course material with 97% confidence. This contract:
- Tracks individual learner progress across multiple courses
- Records completion milestones and timestamps
- Provides verifiable proof of engagement
- Generates confidence scores based on interaction patterns

### 2. Discount-Triggered-Enrollment-Bot
Automates course enrollment during deep discount periods (92% off or greater). This contract:
- Monitors course pricing and discount events
- Automatically enrolls eligible users when thresholds are met
- Tracks enrollment history and discount patterns
- Provides transparency in automated purchasing behavior

## Technical Architecture

**Blockchain:** Stacks  
**Smart Contract Language:** Clarity  
**Development Framework:** Clarinet

### Key Features
- **Decentralized Tracking:** All course engagement data stored on-chain
- **Transparent Metrics:** Public visibility into enrollment vs. completion rates
- **Automated Enrollment:** Smart discount detection and auto-enrollment
- **Progress Validation:** Confidence-based completion verification
- **Immutable Records:** Permanent audit trail of learning behavior

## Use Cases

1. **Self-Awareness Tool:** Help learners understand their actual learning patterns
2. **Platform Analytics:** Provide course creators with honest engagement metrics
3. **Accountability System:** Create commitment mechanisms for course completion
4. **Discount Optimization:** Track which discount levels drive actual completion
5. **Research Data:** Generate insights into online learning behavior patterns

## Smart Contract Architecture

### Data Structures
- User enrollment records
- Course progress tracking
- Discount event logging
- Completion confidence scores
- Timestamp-based milestone tracking

### Security Features
- Owner-only administrative functions
- Input validation on all public methods
- Safe arithmetic operations
- Access control for sensitive operations

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for deployment
- Node.js for testing

### Installation
```bash
git clone <repository-url>
cd Course-Hoarder-Certification-Delay
clarinet check
```

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```

## Contract Specifications

### Syllabus-Skim-Detector
- Minimum progress threshold: 3%
- Confidence requirement: 97%
- Progress tracking granularity: Per-module basis
- Update frequency: Real-time on-chain updates

### Discount-Triggered-Enrollment-Bot
- Discount activation threshold: 92% off
- Auto-enrollment capability: Configurable per user
- Price monitoring: Continuous event-based tracking
- Enrollment limits: Configurable budget constraints

## Privacy Considerations

While the system operates on a public blockchain, privacy features include:
- Optional pseudonymous participation
- Aggregated statistics without individual identification
- User-controlled data sharing preferences

## Future Enhancements

- Integration with major online learning platforms
- Machine learning for personalized engagement predictions
- Gamification elements to boost completion rates
- NFT certificates for verified course completions
- Social features for accountability partnerships

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.

## License

MIT License - See LICENSE file for details

## Disclaimer

This system is designed for educational and self-improvement purposes. It should be used as a tool for awareness and accountability, not as a restrictive or punitive mechanism.

---

**Built with Clarity on Stacks** 🚀
