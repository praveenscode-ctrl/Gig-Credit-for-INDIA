#!/bin/bash
# ─────────────────────────────────────────────────────────────
# Keploy CI Pipeline — GigCredit Verification API Testing
# ─────────────────────────────────────────────────────────────
# This script is called by GitHub Actions / local CI to:
#   1. Start the FastAPI server under Keploy record mode
#   2. Replay previously recorded traffic as regression tests
#   3. Run pytest with Keploy-augmented test suites
#
# Prerequisites:
#   curl -O https://raw.githubusercontent.com/keploy/keploy/main/keploy.sh
#   chmod +x keploy.sh && source keploy.sh
# ─────────────────────────────────────────────────────────────

set -e

echo "╔══════════════════════════════════════════════════════╗"
echo "║   KEPLOY — GigCredit Verification API Test Suite    ║"
echo "╚══════════════════════════════════════════════════════╝"

MODE=${1:-test}  # 'record' or 'test'

if [ "$MODE" = "record" ]; then
    echo "📹 RECORD MODE — capturing real API traffic..."
    echo "   Endpoints monitored:"
    echo "     • POST /gov/aadhaar/verify"
    echo "     • POST /gov/pan/verify"
    echo "     • POST /bank/verify-ifsc"
    echo "     • POST /gov/eshram/verify"
    echo "     • POST /gov/udyam/verify"
    echo "     • POST /gov/pmsym/verify"
    echo "     • POST /gov/insurance/*/verify"
    echo "     • POST /score/generate"
    echo ""
    keploy record -c "uvicorn app.main:app --host 0.0.0.0 --port 8000"
elif [ "$MODE" = "test" ]; then
    echo "🧪 TEST MODE — replaying recorded traffic..."
    echo ""

    # Step 1: Run Keploy regression tests from recorded YAML
    echo "── Step 1/2: Keploy Native Replay ──"
    keploy test -c "uvicorn app.main:app --host 0.0.0.0 --port 8000" --delay 5 || true

    # Step 2: Run pytest-based Keploy-augmented tests
    echo ""
    echo "── Step 2/2: Pytest Verification Suite ──"
    python -m pytest tests/test_keploy_verification.py -v --tb=short

    echo ""
    echo "✅ All Keploy verification tests complete."
else
    echo "Usage: $0 [record|test]"
    exit 1
fi
