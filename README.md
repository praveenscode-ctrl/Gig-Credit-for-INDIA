# GigCredit — Alternative Credit Scoring for Gig Workers

> Empowering India's 300+ million gig workers with fair, transparent, and offline-capable credit scoring using alternative data, on-device AI, and persistent contextual coaching.

---

## 📖 Technical Description & Core Solution

Traditional credit bureaus (CIBIL, Experian) require 6+ months of formal credit history. Over **70% of India's gig workforce** — platform drivers, street vendors, daily-wage workers — are invisible to this system. They cannot access credit, even when they possess consistent income and demonstrate responsible financial behavior.

**GigCredit** solves this by building a **9-step alternative credit scoring pipeline** that evaluates a gig worker's creditworthiness. The entire score calculation runs **completely on-device** (on the edge), ensuring data privacy and offline capability. Financial and identity documents are scanned, parsed, and verified directly via on-device deep learning vision networks and transpiled machine learning models.

---

## 📡 System Architecture

```
┌──────────────────────────────────────────────────────────┐
│                    Flutter Mobile App                    │
│   9-Step Interactive Flow  │  On-Device OCR & ML         │
│   Gnani Voice Playback     │  Mem0 Local Cache           │
└─────────────────────┬────────────────────────────────────┘
                      │ REST API
┌─────────────────────▼────────────────────────────────────┐
│                FastAPI Backend (Python)                  │
│   Aadhaar/PAN OTP Auth  │  Groq LLaMA 3.3 Translation    │
│   Gnani TTS Proxy       │  Mem0 Cloud Sync               │
│   Keploy Mock & Capture │  Scoring Persistence           │
└─────────────────────┬────────────────────────────────────┘
                      │
┌─────────────────────▼────────────────────────────────────┐
│                    MongoDB Atlas Cloud                   │
│   Verified User Records │ Historical Scores & Audits    │
└──────────────────────────────────────────────────────────┘
```

### Repository Structure

```
GigCredit/
├── app/                        # Flutter mobile app (Dart)
│   ├── lib/
│   │   ├── features/           # UI screens by feature (auth, score, report, loans)
│   │   ├── scoring/            # On-device ML scoring engine (m2cgen transpiled models)
│   │   ├── services/           # API, OCR, Gnani Voice, Mem0, and Loan services
│   │   ├── shared/             # Reusable widgets, cards, and UI styling
│   │   └── core/               # App router, themes, and Riverpod providers
│   └── assets/                 # Local assets and JSON configurations
│
├── backend/                    # FastAPI Python backend
│   ├── app/
│   │   ├── api/                # Route handlers (scoring, verification, loans, OTP, Gnani proxy)
│   │   ├── services/           # Core logic (LLM report generators, Mem0 backend helper)
│   │   ├── db/                 # MongoDB database connections
│   │   └── utils/              # Helper utilities
│   ├── scripts/                # Database seeding utilities
│   ├── Dockerfile              # Deployment configuration
│   └── requirements.txt        # Backend dependencies
│
└── ml_pipeline/                # ML training & export pipeline (Python)
    ├── training/               # Model training (pillars + meta-learner + calibration)
    ├── export/                 # m2cgen Dart export code generator
    └── explainability/         # SHAP attribution extraction
```

---

## 📋 The 9-Step Verification & Scoring Flow

GigCredit builds a robust alternative credit score using a highly detailed, 9-stage data compilation flow:

1. **Step 1: Personal Information** (Basic profile details, professional years, work classification, and baseline self-declared income).
2. **Step 2: Identity & KYC** (Aadhaar & PAN verification with real OTP validation, on-device OCR cross-checks, and selfie liveness verification).
3. **Step 3: Financial Activity** (Bank account verification and parsing of 3-6 months bank statement PDFs to build credit/debit transaction profiles).
4. **Step 4: Utility Bills (Optional)** (Electricity, water, gas, rent, and mobile bills to establish address stability and monthly outflow regularity).
5. **Step 5: Professional Proof (Optional)** (Driving Licences, RCs, platform earnings/screenshots, or trade/skill certificates based on Step 1 work type).
6. **Step 6: Government Schemes (Optional)** (Enrollment in welfare programs like eShram, Udyam Registration, Mudra Loans, PM-SYM, and PPF).
7. **Step 7: Insurance Coverage (Optional)** (Active Health, Life, and Vehicle insurance verification to measure safety net resilience).
8. **Step 8: Tax Compliance (Optional)** (ITR filings and GST certificate uploads to verify formal economic contribution).
9. **Step 9: Debt Load & EMIs (Optional)** (Active loan declarations, EMI verification, and real-time Debt-To-Income (DTI) calculations).

---

## 🤖 The 8-Pillar Scoring Model & On-Device ML

All 5 heavy ML models (P1, P2, P3, P4, P6) are **transpiled from Python `.pkl` formats to native Dart** using `m2cgen`. This enables **zero network latency**, **full offline execution**, and **absolute data privacy** because sensitive financial calculations never leave the device.

| Pillar | Name | Algorithm | Weight |
|:---:|:---|:---|:---:|
| **P1** | Income Reliability | LightGBM GBDT | 22% |
| **P2** | Spending Discipline | XGBoost GBDT | 18% |
| **P3** | Debt Servicing | XGBoost (Shallow) | 12% |
| **P4** | Savings Behavior | LightGBM GBDT | 13% |
| **P5** | KYC Identity Quality | Weighted Scorecard | 10% |
| **P6** | Insurance Protection | ExtraTrees Ensemble | 10% |
| **P7** | Social & Welfare Support | Weighted Scorecard | 8% |
| **P8** | Tax Compliance Status | Weighted Scorecard | 7% |

* **Meta-Learner**: A Logistic Regression model compiles the 8 calibrated pillar scores and conformal confidences into a single final score between 300 and 900.
* **Isotonic Calibration**: Standardizes the scoring metrics across diverse gig worker types.

---

## 🛠️ Tech Stack

| Layer | Technology |
|:---|:---|
| **Mobile App** | Flutter (Dart), Firebase Auth, Riverpod, SharedPreferences |
| **Backend API** | FastAPI (Python 3.11), Uvicorn, Motor (Async MongoDB Driver) |
| **Database** | MongoDB Atlas (Cloud Database) |
| **ML Engine** | XGBoost, LightGBM, ExtraTrees, scikit-learn |
| **Model Compiler** | m2cgen (Transpiles Python trained weights to native Dart code) |
| **XAI (Explainability)** | SHAP (SHapley Additive exPlanations) game-theoretic feature attribution |
| **Generative AI** | Groq API (LLaMA 3.3-70B Versatile for natural language credit advice) |
| **OCR** | Google ML Kit (on-device text recognition) |

---

## 🔗 Partner & Advanced Integrations

We have integrated three core advanced systems to elevate the reliability, accessibility, and personalization of the GigCredit platform:

### 1. ⚙️ Keploy — API testing & Mocking
Integrated into our FastAPI backend to auto-generate test cases and mock dependencies directly from real API traffic across our critical government-verification endpoints (Aadhaar/UIDAI, PAN/NSDL, bank IFSC, eShram, PM-SYM, Udyam). 
- **Deterministic Mocking**: Automatically intercepts and mocks external API calls to downstream servers, preventing rate limits and blocking dependencies during demos.
- **Auto-Generated Regressions**: Captures actual API request-response pairs during testing/manual runs to construct a complete test suite without writing assertions by hand.

### 2. 🗣️ Gnani AI — Voice-Based Multilingual Layer
Integrated directly into our post-scoring report and explainability modules, working alongside the Groq LLaMA 3.3-70B translation layer.
- **Multilingual TTS**: Translates the generated credit report and SHAP-based explanations into Hindi, Tamil, Telugu, Kannada, or English.
- **Accessibility**: Automatically synthesizes human-like voice outputs using Gnani AI Aura TTS models so low-literacy or visually impaired gig workers can hear their credit status and action plan.

### 3. 🧠 Mem0 — Persistent Explainability Memory
An intelligent persistent memory layer built into both our backend and Flutter application to track user progress across sessions.
- **Cross-Session Memory**: Remembers previous scores, prior "what-if" simulations, and whether the user followed earlier financial advice (e.g. filing ITR, joining eShram).
- **Personalized Coaching**: Transforms a one-time score generator into a continuous, contextual financial coach. It compares score deltas and highlights progress without demanding re-upload of previous documents.

---

## ⚡ Deployment & Setup

### Backend API Setup
1. Move to the backend folder:
   ```bash
   cd backend
   ```
2. Install the required Python packages:
   ```bash
   pip install -r requirements.txt
   ```
3. Set up the environment variables:
   ```bash
   cp .env.example .env
   # Add your MONGODB_URI, GROQ_API_KEY, GNANI_API_KEY, and MEM0_API_KEY
   ```
4. Run the API locally:
   ```bash
   uvicorn app.main:app --reload --port 8000
   ```

### Flutter Mobile App Setup
1. Move to the app folder:
   ```bash
   cd app
   ```
2. Install the Flutter packages:
   ```bash
   flutter pub get
   ```
3. Launch the app on your phone/emulator:
   ```bash
   flutter run
   ```
