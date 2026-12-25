#!/usr/bin/env bash
# Build resume PDFs from the shared resume-content.tex via Tectonic.
# The résumé ships as two content-grounded formats, both from resume-content.tex:
#   1-page (concise)  -> ../public/resume.pdf
#   2-page (detailed) -> ../public/resume-2page.pdf
# Plus two standalone framings: resume-academic.pdf and resume-business.pdf.
#
# Tokens substituted at build time (kept out of committed source):
#   CONTACT_EMAIL  <- $RESUME_EMAIL      (default punit.mishra09@gmail.com)
#   RESUMELOCATION <- $RESUME_LOCATION   (default "Bay Area, CA")
set -euo pipefail
cd "$(dirname "$0")"

EMAIL="${RESUME_EMAIL:-punit.mishra09@gmail.com}"
PUBLIC="${PUBLIC_DIR:-../public}"
mkdir -p "$PUBLIC"

# Single location in the header. The résumé ships as two content-grounded
# formats — 1-page and 2-page — both built from resume-content.tex. No
# per-location variants.
LOCATION="${RESUME_LOCATION:-Bay Area, CA}"

build_one() {
  local driver="$1" out="$2" location="$3"
  local tmp; tmp="$(mktemp -d)"
  cp "$driver" "$tmp/"
  sed "s|CONTACT_EMAIL|${EMAIL}|g; s|CONTACT\\\\_EMAIL|${EMAIL}|g; s|RESUMELOCATION|${location}|g" \
    resume-content.tex > "$tmp/resume-content.tex"
  tectonic --outdir "$tmp" "$tmp/$driver" >/dev/null 2>&1
  cp "$tmp/${driver%.tex}.pdf" "$PUBLIC/$out"
  echo "Built $PUBLIC/$out ($(du -h "$PUBLIC/$out" | cut -f1)) — $location"
  rm -rf "$tmp"
}

# Standalone variants — content lives inline in the driver (no shared content
# include), so we sed the driver itself. Built once at the Bay Area location.
build_standalone() {
  local driver="$1" out="$2" location="$3"
  local tmp; tmp="$(mktemp -d)"
  sed "s|CONTACT_EMAIL|${EMAIL}|g; s|CONTACT\\\\_EMAIL|${EMAIL}|g; s|RESUMELOCATION|${location}|g" \
    "$driver" > "$tmp/$driver"
  tectonic --outdir "$tmp" "$tmp/$driver" >/dev/null 2>&1
  cp "$tmp/${driver%.tex}.pdf" "$PUBLIC/$out"
  echo "Built $PUBLIC/$out ($(du -h "$PUBLIC/$out" | cut -f1)) — $location"
  rm -rf "$tmp"
}

# The two formats, both grounded in resume-content.tex.
build_one resume.tex       "resume.pdf"       "$LOCATION"
build_one resume-2page.tex "resume-2page.pdf" "$LOCATION"

# Alternate framings (Bay Area only) — academic/CV and business-impact.
build_standalone resume-academic.tex "resume-academic.pdf" "Bay Area, CA"
build_standalone resume-business.tex "resume-business.pdf" "Bay Area, CA"

echo "Email embedded: $EMAIL"
