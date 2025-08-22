# Research Collaboration and Academic Publishing System

A decentralized academic publishing platform built on Stacks blockchain using Clarity smart contracts. This system manages the complete research lifecycle from submission to publication, peer review, and impact tracking.

## System Architecture

The platform consists of five interconnected smart contracts:

### 1. Research Registry (`research-registry.clar`)
- Manages research paper submissions and metadata
- Tracks paper status throughout the publication pipeline
- Handles author information and affiliations
- Stores paper abstracts, keywords, and categories

### 2. Peer Review Manager (`peer-review-manager.clar`)
- Coordinates the peer review process
- Manages reviewer assignments and qualifications
- Tracks review submissions and ratings
- Handles review conflicts and appeals

### 3. Citation Network (`citation-network.clar`)
- Tracks citations between papers
- Calculates impact metrics and h-index
- Manages citation verification
- Provides citation analytics and reporting

### 4. Access Control (`access-control.clar`)
- Manages open access vs subscription models
- Handles payment processing for subscriptions
- Controls access permissions and licensing
- Tracks usage statistics and analytics

### 5. Data Integrity (`data-integrity.clar`)
- Ensures research data reproducibility
- Manages data sharing protocols
- Detects plagiarism and academic misconduct
- Maintains audit trails for all activities

## Key Features

- **Transparent Peer Review**: All review processes are recorded on-chain with reviewer anonymity preserved
- **Impact Measurement**: Real-time citation tracking and impact factor calculations
- **Open Access Support**: Flexible publishing models supporting both open access and subscription-based content
- **Data Reproducibility**: Immutable storage of research data and methodology
- **Academic Integrity**: Automated plagiarism detection and misconduct reporting

## Contract Interactions

The contracts work together to provide a complete publishing ecosystem:
- Research papers are submitted through the Registry
- Peer Review Manager coordinates review assignments
- Citation Network tracks paper relationships and impact
- Access Control manages publication and subscription models
- Data Integrity ensures research quality and reproducibility

## Getting Started

1. Install dependencies: `npm install`
2. Run tests: `npm test`
3. Deploy contracts: `clarinet deploy`
4. Initialize system: Run initialization scripts

## Testing

The system includes comprehensive tests using Vitest covering:
- Contract deployment and initialization
- Research submission and review workflows
- Citation tracking and impact calculations
- Access control and payment processing
- Data integrity and plagiarism detection

## Configuration

- `Clarinet.toml`: Blockchain configuration and contract deployment settings
- `package.json`: Node.js dependencies and test scripts
- Test files: Comprehensive test suite for all contract functionality
