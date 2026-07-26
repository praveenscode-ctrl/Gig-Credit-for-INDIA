# GigCredit — Complete Input Details (Step 1 to Step 9)

> **Steps 1–3 are MANDATORY.** Steps 4–8 are OPTIONAL enrichment modules that boost the credit score. Step 9 (Generate Score) is the final action.

---

## 📋 Step 1 — Personal Information (MANDATORY)

> Basic profile and self-declared income. This is the foundation for all cross-validations in later steps.

### Mandatory Fields (12)

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 1 | **Full Name** | Text | Min 2 characters | `Praveen Kumar` |
| 2 | **Date of Birth** | Date Picker | Must be a valid date, age ≥ 18 | `15/03/1998` |
| 3 | **Mobile Number** | Number (10 digits) | Exactly 10 digits | `9876543210` |
| 4 | **Current Address** | Text | Min 10 characters | `42, Gandhi Nagar, Chennai - 600020` |
| 5 | **Same as Permanent Address** | Toggle (Yes/No) | — | `Yes` / `No` |
| 6 | **Permanent Address** | Text | Min 10 chars (shown only if toggle = No) | `12, MG Road, Coimbatore - 641001` |
| 7 | **State** | Dropdown | All 28 Indian states + 8 UTs | `Tamil Nadu` |
| 8 | **Work Type** | Dropdown | `platform_worker`, `vendor`, `tradesperson`, `freelancer` | `platform_worker` |
| 9 | **Self-Declared Monthly Income (₹)** | Number | Must be > 0 | `25000` |
| 10 | **Years in Profession** | Stepper (1–30) | Integer ≥ 1 | `3` |
| 11 | **Number of Dependents** | Stepper (0–10) | Integer ≥ 0 | `2` |
| 12 | **Vehicle Ownership** | Toggle (Yes/No) | — | `Yes` |

### Optional Fields (1)

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 13 | **Secondary Income (₹)** | Number | Optional, numeric | `5000` |

### Internal Processing
- Stores all data into `verifiedProfileProvider.personalInfo`
- Step1Validator runs format checks on all fields
- Self-declared income becomes the **baseline** for cross-validation in Steps 3, 8, and 9

---

## 🆔 Step 2 — KYC Verification (MANDATORY)

> Aadhaar + PAN verification with OTP, document upload, OCR extraction, and selfie liveness.

### Text Inputs (2)

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 1 | **Aadhaar Number** | Number (12 digits) | Exactly 12 digits, Verhoeff checksum | `1234 5678 9012` |
| 2 | **PAN Number** | Alphanumeric (10 chars) | Format: `ABCDE1234F` | `BXYPK1234L` |

### Verification Actions (2)

| # | Action | Process |
|---|--------|---------|
| 1 | **Verify Aadhaar** | Sends OTP → User enters 6-digit OTP → Backend validates |
| 2 | **Verify PAN** | Sends OTP → User enters 6-digit OTP → Backend validates |

### Document Uploads (4)

| # | Upload | Format | OCR Extracts |
|---|--------|--------|-------------|
| 1 | **Aadhaar Front** | JPG / PNG / WEBP | Name, DOB, Aadhaar Number, Gender |
| 2 | **Aadhaar Back** | JPG / PNG / WEBP | Address, PIN Code |
| 3 | **PAN Card** | JPG / PNG / WEBP | Name, DOB, PAN Number, Father's Name |
| 4 | **Selfie (Liveness)** | Camera capture | Face verification against Aadhaar photo |

### Internal Processing
- **PaddleOCR** runs on-device to extract text from uploaded images
- Cross-validates OCR name vs typed name, OCR DOB vs typed DOB
- Name fuzzy match score (0.0–1.0) computed between Aadhaar name and PAN name
- Face liveness check via `DemoFaceVerifier`
- Updates `verifiedProfileProvider.kycInfo`

---

## 🏦 Step 3 — Bank Account & Statement (MANDATORY)

> Bank account details + bank statement PDF upload for transaction analysis.

### Primary Bank — Text Inputs (7)

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 1 | **Bank Name** | Text | Required | `State Bank of India` |
| 2 | **Account Holder Name** | Text | Required, cross-checked against Step 1 name | `Praveen Kumar` |
| 3 | **Branch Name** | Text | Required | `Anna Nagar, Chennai` |
| 4 | **Account Number** | Number | Required, verified via backend API | `20345678901` |
| 5 | **IFSC Code** | Alphanumeric (11 chars) | Format: `SBIN0001234`, verified via API | `SBIN0001234` |
| 6 | **MICR Code** | Number (9 digits) | Optional | `600002001` |
| 7 | **UPI ID** | Text | Optional | `praveen@ybl` |

### Primary Bank — Document Upload (1)

| # | Upload | Format | OCR/Parser Extracts |
|---|--------|--------|---------------------|
| 1 | **Bank Statement (3–6 months)** | PDF | Account holder name, account number, IFSC, monthly credits, monthly debits, all transactions (date, description, amount, type) |

### Secondary Bank (Optional Toggle)

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 1 | **Secondary Bank Name** | Text | Required if toggled | `HDFC Bank` |
| 2 | **Account Holder Name** | Text | Required if toggled | `Praveen Kumar` |
| 3 | **Branch Name** | Text | Required if toggled | `T Nagar, Chennai` |
| 4 | **Account Number** | Number | Required if toggled | `50100234567890` |
| 5 | **IFSC Code** | Alphanumeric | Required if toggled | `HDFC0001234` |
| 6 | **MICR Code** | Number | Optional | `600240002` |
| 7 | **Secondary Bank Statement** | PDF | Same as primary | — |

### Verification Actions (2)

| # | Action | Process |
|---|--------|---------|
| 1 | **Verify IFSC** | Backend API call to validate IFSC code and return bank/branch details |
| 2 | **Verify Account** | Backend API call to validate account number |

### Internal Processing
- PDF parsed using **SyncfusionPDF** text extractor
- Bank-specific parsers detect the bank format (SBI, HDFC, Axis, ICICI, Fincare, etc.)
- Transactions categorized into: `salary`, `gig_income`, `gov_credit`, `insurance_debit`, `emi_debit`, `loan_credit`, `rent_debit`, `utility_debit`, `other`
- Monthly credit/debit arrays computed for income stability analysis
- Average monthly credits cross-checked against Step 1 self-declared income
- Account holder name cross-checked against Step 1 name
- Updates `verifiedProfileProvider.bankInfo`

---

## 💡 Step 4 — Utility Bills (OPTIONAL)

> Proves address stability and regular bill payment history. Toggle ON only the bills you have.

### Module Toggles (6)

| # | Toggle | Modules Unlocked |
|---|--------|-----------------|
| 1 | **Electricity Bill** | Consumer No., Name on Bill, Monthly Amount, Bill Upload (up to 6) |
| 2 | **Water Bill** | Consumer No., Name on Bill, Monthly Amount, Bill Upload (up to 6) |
| 3 | **Gas Bill** | Consumer No., Name on Bill, Monthly Amount, Bill Upload (up to 6) |
| 4 | **Mobile Recharge** | Mobile No., Account No., Name on Bill, Monthly Amount, Bill Upload (up to 6) |
| 5 | **Internet/Broadband** | Account No., Name on Bill, Monthly Amount, Bill Upload (up to 6) |
| 6 | **Rent Agreement** | Tenant Name, Landlord Name, Address, Monthly Rent, Rent Agreement Upload (up to 6) |

### Per-Module Inputs (example: Electricity)

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 1 | **Consumer Number** | Text | Required if toggled | `123456789` |
| 2 | **Name on Bill** | Text | Cross-checked against Step 1 name | `Praveen Kumar` |
| 3 | **Monthly Amount (₹)** | Number | Must be > 0 | `1200` |
| 4 | **Bill Upload** | JPG / PNG / PDF | OCR extracts consumer no., name, amount | (up to 6 consecutive bills) |

### Internal Processing
- Bill amounts cross-validated against bank statement debit transactions
- Consumer names cross-checked against Step 1 declared name
- Mobile number on recharge bill matched against Step 1 mobile
- Rent debit matched against bank statement rent debits
- Backend API called for EB verification (non-blocking)
- Updates `verifiedProfileProvider.utilityInfo`

---

## 🔧 Step 5 — Work Proof (OPTIONAL)

> Work-type-specific documents. The fields shown depend on the Work Type selected in Step 1.

### Type A: Platform Worker (Ola/Uber/Swiggy/Zomato)

| # | Field / Upload | Input Type | Validation | Example |
|---|---------------|-----------|------------|---------|
| 1 | **Platform ID / Vehicle Registration** | Text | Format: `TN09AB1234` | `TN09AB1234` |
| 2 | **RC (Registration Certificate)** | Image Upload | OCR extracts owner name, vehicle no. | — |
| 3 | **Driving Licence Front** | Image Upload | OCR extracts name, DL number | — |
| 4 | **Driving Licence Back** | Image Upload | OCR extracts validity, address | — |
| 5 | **Vehicle Insurance** | Image Upload | OCR extracts policy holder, vehicle no. | — |
| 6 | **Earning Screenshots (up to 3)** | Image Upload | — | Swiggy / Ola earning screen |
| 7 | **UPI Transaction History** | Image Upload | — | PhonePe / GPay history |

### Type B: Street Vendor

| # | Field / Upload | Input Type | Validation | Example |
|---|---------------|-----------|------------|---------|
| 1 | **SVANidhi Vendor ID** | Text | Required | `SVN12345678` |
| 2 | **SVANidhi Certificate** | Image Upload | — | — |
| 3 | **Trade Licence** | Image Upload | — | — |

### Type C: Tradesperson (Plumber, Electrician, etc.)

| # | Field / Upload | Input Type | Validation | Example |
|---|---------------|-----------|------------|---------|
| 1 | **Skill Certificate ID (NSDC)** | Text | Required | `NSDC-2023-457892` |
| 2 | **Skill Certificate** | Image Upload | — | — |
| 3 | **Work Order / Invoice** | Image Upload | — | — |

### Type D: Freelancer

| # | Field / Upload | Input Type | Validation | Example |
|---|---------------|-----------|------------|---------|
| 1 | **Freelance Profile Screenshot** | Image Upload | — | Fiverr / Upwork profile |
| 2 | **Invoices (up to 3)** | Image Upload | — | Client payment invoices |

### Internal Processing
- Vehicle Registration verified via backend API → returns owner name
- RC owner name cross-checked against Step 1 name
- DL name cross-checked against Step 1 name
- Updates `verifiedProfileProvider.workInfo`

---

## 🏛️ Step 6 — Government Schemes (OPTIONAL)

> Proves enrollment in government welfare/enterprise programs. Toggle ON only schemes you are registered with.

### Scheme Toggles & Inputs (7 schemes)

| # | Scheme | ID Field | Upload | API Verification |
|---|--------|----------|--------|-----------------|
| 1 | **PM SVANidhi** | SVANidhi Vendor ID | Certificate Upload | ✗ |
| 2 | **eShram** | UAN (12 digits) | eShram Card Upload | ✓ (eShram API) |
| 3 | **PM-SYM** | Account Number | Enrollment Receipt | ✓ (PM-SYM API) |
| 4 | **PMJJBY** | URN Number | Policy Document | ✗ |
| 5 | **Mudra Loan** | Mudra Account No. | Sanction Letter | ✗ |
| 6 | **PPF** | PPF Account No. | Passbook Upload | ✗ |
| 7 | **Udyam Registration** | Udyam Reg. No. (`UDYAM-XX-00-0000000`) | Udyam Certificate | ✓ (Udyam API) |

### Internal Processing
- eShram UAN validated (must be exactly 12 digits)
- Udyam registration number format validated (`UDYAM-XX-00-0000000`)
- Government credit transactions matched in bank statement
- Backend APIs called for eShram, Udyam, PM-SYM verification (non-blocking)
- eShram card OCR: name cross-checked against Step 1 name, UAN cross-checked against typed UAN
- Updates `verifiedProfileProvider.govSchemesInfo`

---

## 🛡️ Step 7 — Insurance (OPTIONAL)

> Proves financial responsibility through insurance coverage. Toggle ON only policies you hold.

### Policy Toggles & Inputs (3 types)

| # | Insurance Type | Inputs | Upload |
|---|---------------|--------|--------|
| 1 | **Health Insurance** | Policy Number, Policy Holder Name | Policy Document Upload |
| 2 | **Vehicle Insurance** | Policy Number, Policy Holder Name | Policy Document Upload |
| 3 | **Life Insurance** | Policy Number, Policy Holder Name | Policy Document Upload |

### Per-Policy Inputs

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 1 | **Policy Number** | Text | Required if toggled | `HI-2024-98765` |
| 2 | **Policy Holder Name** | Text | Cross-checked against Step 1 name (fuzzy match) | `Praveen Kumar` |
| 3 | **Policy Document** | JPG / PNG / PDF | OCR extracts policy number, holder name | — |

### Internal Processing
- Policy holder names fuzzy-matched against Step 1 declared name
- Insurance premium debits matched against bank statement transactions
- OCR extracted policy number cross-checked against typed policy number
- Backend APIs called for health, vehicle, and life insurance verification (non-blocking)
- Updates `verifiedProfileProvider.insuranceInfo`

---

## 📊 Step 8 — Tax Compliance (OPTIONAL)

> Proves formal economic participation through tax filing history.

### ITR Section (Toggle: "I have filed ITR")

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 1 | **PAN Number (for ITR)** | Alphanumeric | Must match Step 2 KYC PAN | `BXYPK1234L` |
| 2 | **Name on ITR** | Text | Cross-checked against Step 1 name | `Praveen Kumar` |
| 3 | **Annual Income on ITR (₹)** | Number | Cross-checked against bank monthly avg × 12 | `300000` |
| 4 | **Assessment Year** | Dropdown | `2024-25`, `2023-24`, `2022-23` | `2024-25` |
| 5 | **ITR Acknowledgement Upload** | PDF / Image | OCR extracts PAN, name, income | — |
| 6 | **Form 26AS Upload** | PDF / Image | Optional supplementary proof | — |

### GST Section (Toggle: "I have GST Registration")

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 1 | **GSTIN** | Alphanumeric (15 chars) | Format: `29ABCDE1234F1Z5` | `33BXYPK1234L1ZA` |
| 2 | **Legal Name** | Text | Cross-checked against Step 1 name | `Praveen Kumar` |
| 3 | **Annual Turnover (₹)** | Number | Optional | `500000` |
| 4 | **GST Certificate Upload** | PDF / Image | OCR extracts GSTIN, legal name | — |

### Internal Processing
- ITR PAN **hard-validated** against Step 2 KYC PAN (must match exactly)
- ITR annual income converted to monthly → compared against bank average monthly credits (60%–140% tolerance)
- GSTIN format validated with regex
- Backend APIs called for GST filing history and ITR verification (non-blocking)
- Updates `verifiedProfileProvider.taxInfo`

---

## 💰 Step 9 — EMI & Active Loans (OPTIONAL → GENERATE SCORE)

> Declare existing loan obligations for DTI (Debt-to-Income) ratio calculation. After this step, the user can **Generate Credit Score**.

### Inputs

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 1 | **Has Active Loans** | Toggle (Yes/No) | — | `Yes` |

### Per-Loan Entry (can add multiple loans)

| # | Field | Input Type | Validation | Example |
|---|-------|-----------|------------|---------|
| 1 | **Lender / Loan Type** | Text | Required | `HDFC Personal Loan` |
| 2 | **Monthly EMI (₹)** | Number | Must be > 0 | `5000` |
| 3 | **Previous EMI Date** | Date Picker | Must be before latest date | `15/05/2026` |
| 4 | **Latest EMI Date** | Date Picker | Must be recent | `15/06/2026` |

### Internal Processing
- EMI amounts matched against bank statement debit transactions (fuzzy matching)
- DTI (Debt-to-Income) ratio calculated: `Total Monthly EMI ÷ Self-Declared Income`
- DTI > 40% triggers a soft warning
- DTI > 60% triggers a strong warning (significantly reduces credit score)
- Loan credits and disbursements detected in bank transactions
- Backend API called to verify loans and check for undisclosed loans (non-blocking)
- Updates `verifiedProfileProvider.emiLoansInfo`

---

## 🎯 After Step 9 — Score Generation

Once the user completes the mandatory steps (1–3) and optionally fills steps 4–8, clicking **"Generate Score"** triggers:

1. **Feature Engineering** — 115 features extracted from all verified data
2. **8-Pillar Scoring** — Each pillar scored by a dedicated ML model (P1–P8)
3. **Calibration** — Isotonic regression calibrates raw scores
4. **Meta-Learner** — Logistic Regression combines 8 pillar scores + confidences + cross-features → final probability
5. **Score Mapping** — Probability mapped to 300–900 GigCredit Score
6. **SHAP Explainability** — Top positive and negative factors computed
7. **LLM Narrative** — AI-generated credit report with personalized advice
8. **Cleanup** — All temporary uploaded documents permanently deleted from device

### Output

| Field | Example |
|-------|---------|
| **GigCredit Score** | `687` |
| **Grade** | `B+` |
| **Risk Band** | `Medium` |
| **Confidence** | `82.3%` |
| **Top Strengths** | `Consistent bank deposits`, `Vehicle ownership` |
| **Top Concerns** | `High DTI ratio`, `No tax filing` |
| **AI Report** | Personalized credit narrative with improvement suggestions |

---

## 📊 Total Input Summary

| Category | Count |
|----------|-------|
| **Mandatory Text Fields** | ~21 (Steps 1–3) |
| **Mandatory Document Uploads** | ~6 (Aadhaar front/back, PAN, Selfie, Bank Statement, IFSC/Acc verify) |
| **Optional Text Fields** | ~40+ (Steps 4–8, depending on toggles) |
| **Optional Document Uploads** | ~30+ (Steps 4–8, depending on toggles) |
| **API Verifications** | 12+ (Aadhaar OTP, PAN OTP, IFSC, Account, Vehicle, eShram, Udyam, PM-SYM, Insurance ×3, GST, ITR, Loans) |
| **Total Possible Inputs** | **60–80+ fields** |

---

*Generated for GigCredit — Alternative Credit Scoring for India's Gig Workers*
