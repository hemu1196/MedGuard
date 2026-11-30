#!/bin/bash
# MEDGUARD — Vercel Deployment Script
# Usage: ./deploy_vercel.sh [--preview]
#
# Builds the Flutter web application and deploys to Vercel.
# Pass --preview to deploy a preview (non-production) build.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BUILD_DIR="$PROJECT_ROOT/build/web"
VERCEL_CONFIG="$SCRIPT_DIR/vercel.json"

echo "🏥 MEDGUARD Vercel Deployment"
echo "=============================="
echo ""

# Step 1: Build Flutter web
echo "📦 Building Flutter web (release)..."
cd "$PROJECT_ROOT"
flutter build web --release
echo "✅ Build complete"
echo ""

# Step 2: Copy vercel.json into build output
echo "📋 Copying Vercel configuration..."
cp "$VERCEL_CONFIG" "$BUILD_DIR/vercel.json"
echo "✅ Configuration ready"
echo ""

# Step 3: Deploy
DEPLOY_FLAG="--prod"
if [[ "${1:-}" == "--preview" ]]; then
  DEPLOY_FLAG=""
  echo "🔍 Deploying PREVIEW..."
else
  echo "🚀 Deploying to PRODUCTION..."
fi

cd "$BUILD_DIR"
vercel deploy $DEPLOY_FLAG --yes

echo ""
echo "✅ Deployment complete!"
echo ""
echo "🌐 Production URL: https://medguard-bice.vercel.app"
echo "📊 Dashboard:      https://vercel.com/hemu1196s-projects/medguard"
