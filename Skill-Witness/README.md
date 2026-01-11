# Peer-to-Peer Skill Credential System

A blockchain-based smart contract system for transparent, consensus-driven skill validation. This contract enables evaluators to assess candidates and earn reputation for accurate evaluations, while candidates receive verifiable credentials based on peer consensus.

## Overview

The Skill Credential System creates a decentralized framework for skill certification where:

- Candidates request evaluations for specific skills
- Multiple evaluators independently assess candidates
- Consensus mechanisms ensure evaluation quality
- Reputation scoring incentivizes accurate assessments
- Blockchain verification provides tamper-proof credentials

## Core Features

### User Management

Users must register on the platform before participating as either candidates or evaluators. Each user profile tracks:

- Active status
- Certified skills list (up to 20 skills)
- Global reputation score
- Total evaluations given
- Outlier evaluation count

### Skill Registration

Administrators can register new skill types with:

- Skill title (up to 50 characters)
- Detailed description (up to 200 characters)
- Passing threshold score
- Skill category classification

### Evaluation Process

The evaluation workflow consists of three phases:

1. **Request**: Candidate initiates evaluation for a specific skill
2. **Assessment**: Evaluators submit independent scores (0-100)
3. **Finalization**: Candidate completes evaluation and receives certification decision

### Reputation System

The contract maintains two levels of reputation:

**Global Reputation**: Overall platform standing based on all evaluations
**Domain Reputation**: Skill-specific reputation for targeted expertise

Evaluators earn or lose reputation based on consensus participation:

- Consensus evaluations: +2 reputation points
- Outlier evaluations: -5 reputation points

## Constants and Parameters

### System Configuration

- Minimum required evaluators: 3
- Maximum allowed evaluators: 20
- Certification threshold: 70/100
- Maximum consensus deviation: 15 points
- Outlier reputation penalty: 5 points
- Consensus reputation reward: 2 points

### Error Codes

- 100: Unauthorized access
- 101: User already registered
- 102: User not registered
- 103: Insufficient evaluators
- 104: Evaluation already exists
- 105: Maximum evaluators reached
- 106: Invalid score range
- 107: Skill not found
- 108: Invalid input

## Public Functions

### register-user

Creates a new user profile for platform participation.

**Parameters**: None

**Returns**: Success confirmation or error

**Usage**:
```clarity
(contract-call? .skill-credential register-user)
```

### create-skill

Registers a new skill type (administrator only).

**Parameters**:
- title: string-ascii 50
- details: string-ascii 200
- threshold: uint
- category: string-ascii 50

**Returns**: Success confirmation or error

**Restrictions**: Only callable by contract administrator

### request-evaluation

Initiates evaluation process for a specific skill.

**Parameters**:
- skill-id: uint

**Returns**: Success confirmation or error

**Requirements**: User must be registered, skill must exist

### submit-evaluation

Records an evaluator's assessment score.

**Parameters**:
- skill-id: uint
- candidate: principal
- score: uint (0-100)

**Returns**: Success confirmation or error

**Requirements**: 
- Both evaluator and candidate must be registered
- Evaluator cannot assess themselves
- Evaluator cannot submit multiple evaluations for same assessment
- Score must be between 0-100

### finalize-evaluation

Completes evaluation and determines certification outcome.

**Parameters**:
- skill-id: uint

**Returns**: Success confirmation or error

**Requirements**: Minimum 3 evaluators must have submitted scores

**Effects**:
- Updates all evaluator reputations based on consensus
- Records final certification decision
- Calculates average score and variance

## Read-Only Functions

### get-user-profile

Retrieves complete user profile data.

**Parameters**: user (principal)

**Returns**: User profile or none

### get-skill-info

Retrieves skill definition and metadata.

**Parameters**: skill-id (uint)

**Returns**: Skill information or none

### get-evaluation-status

Retrieves evaluation progress and results.

**Parameters**: 
- skill-id: uint
- candidate: principal

**Returns**: Evaluation data or none

### get-evaluator-count

Returns count of evaluators for specific evaluation.

**Parameters**:
- skill-id: uint
- candidate: principal

**Returns**: Number of evaluators (uint)

### get-user-reputation

Returns user's overall platform reputation.

**Parameters**: user (principal)

**Returns**: Reputation score (uint)

### get-skill-reputation

Returns user's reputation within specific skill domain.

**Parameters**:
- user: principal
- skill-id: uint

**Returns**: Domain reputation score (uint)

### get-evaluation-details

Returns comprehensive evaluation data and analytics.

**Parameters**:
- skill-id: uint
- candidate: principal

**Returns**: Complete evaluation record or none

## Consensus Mechanism

The system uses statistical analysis to maintain evaluation quality:

### Score Aggregation

All submitted scores are averaged to determine the final assessment result.

### Variance Calculation

Standard deviation is computed to measure score distribution and identify outliers.

### Consensus Determination

Evaluators whose scores deviate by more than 15 points from the mean are considered outliers and receive reputation penalties. Those within the consensus range receive reputation rewards.

## Data Structures

### user-profiles

Maps principal to user profile containing:
- is-active: bool
- certified-skills: list of uint
- global-reputation: uint
- total-evaluations-given: uint
- outlier-evaluation-count: uint

### evaluator-skill-reputation

Maps evaluator and skill-id to domain metrics:
- domain-reputation: uint
- domain-evaluation-count: uint
- consensus-evaluation-count: uint

### skill-definitions

Maps skill-id to skill metadata:
- skill-title: string-ascii 50
- skill-details: string-ascii 200
- passing-threshold: uint
- skill-category: string-ascii 50

### active-evaluations

Maps skill-id and candidate to evaluation state:
- evaluator-list: list of principals
- score-list: list of uint
- is-certified: bool
- started-at-block: uint
- average-score: uint
- score-variance: uint

## Usage Example

### Complete Evaluation Workflow

```clarity
;; Step 1: Register users
(contract-call? .skill-credential register-user)

;; Step 2: Admin creates skill
(contract-call? .skill-credential create-skill 
    "Smart Contract Development" 
    "Proficiency in writing and deploying blockchain smart contracts"
    u70
    "Blockchain")

;; Step 3: Candidate requests evaluation
(contract-call? .skill-credential request-evaluation u0)

;; Step 4: Evaluators submit scores
(contract-call? .skill-credential submit-evaluation u0 'candidate-principal u85)
(contract-call? .skill-credential submit-evaluation u0 'candidate-principal u78)
(contract-call? .skill-credential submit-evaluation u0 'candidate-principal u82)

;; Step 5: Candidate finalizes evaluation
(contract-call? .skill-credential finalize-evaluation u0)

;; Step 6: Check certification status
(contract-call? .skill-credential get-evaluation-status u0 'candidate-principal)
```

## Security Considerations

### Access Control

- Only the contract administrator can create new skills
- Evaluators cannot assess themselves
- Each evaluator can submit only one score per assessment

### Input Validation

- All string inputs are validated for length constraints
- Scores must be within 0-100 range
- Threshold values must be positive and within bounds

### Consensus Protection

- Minimum evaluator requirement prevents single-evaluator bias
- Maximum evaluator limit prevents spam attacks
- Reputation penalties discourage malicious evaluations