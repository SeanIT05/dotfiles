#!/usr/bin/env bash

# Praktikum 02 - Aufgabe 3b
# TLS-Zertifikatsinformationen auslesen

set -Eeuo pipefail

CERT="${1:-h-da-server.pem}"

fail() {
    printf 'Fehler: %s\n' "$*" >&2
    exit 1
}

# Prüfen, ob OpenSSL vorhanden ist
command -v openssl >/dev/null 2>&1 || fail "OpenSSL wurde nicht gefunden."

# Zertifikatsdatei überprüfen
[[ -r "$CERT" ]] || fail "Zertifikat '$CERT' nicht gefunden oder nicht lesbar."

openssl x509 -in "$CERT" -noout >/dev/null 2>&1 \
    || fail "Keine gültige X.509-Zertifikatsdatei."

# Subject: Zertifikatsinhaber
SUBJECT=$(openssl x509 -in "$CERT" -noout -subject -nameopt RFC2253 \
    | sed -E 's/^[[:space:]]*subject[[:space:]]*=[[:space:]]*//')

# Issuer: Aussteller
ISSUER=$(openssl x509 -in "$CERT" -noout -issuer -nameopt RFC2253 \
    | sed -E 's/^[[:space:]]*issuer[[:space:]]*=[[:space:]]*//')

# Gültigkeitszeitraum
NOT_BEFORE=$(openssl x509 -in "$CERT" -noout -startdate \
    | sed 's/^notBefore=//')

NOT_AFTER=$(openssl x509 -in "$CERT" -noout -enddate \
    | sed 's/^notAfter=//')

# Subject Alternative Name
SAN=$(openssl x509 -in "$CERT" -noout -ext subjectAltName 2>/dev/null \
    | sed '1d' | tr '\n' ' ' \
    | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//; s/[[:space:]]+/ /g' \
    || true)

[[ -n "$SAN" ]] || SAN="Nicht vorhanden oder nicht gefunden"

# Informationen zum öffentlichen Schlüssel
KEY_INFO=$(openssl x509 -in "$CERT" -noout -text | awk '
    /Subject Public Key Info:/ { in_key = 1; next }
    in_key && /X509v3/ { exit }

    in_key && /Public Key Algorithm:/ {
        sub(/^.*Public Key Algorithm:[[:space:]]*/, "")
        print "ALGORITHM=" $0
    }

    in_key && /Public-Key:/ {
        sub(/^.*Public-Key:[[:space:]]*/, "")
        print "SIZE=" $0
    }

    in_key && /ASN1 OID:/ {
        sub(/^.*ASN1 OID:[[:space:]]*/, "")
        print "CURVE_OID=" $0
    }

    in_key && /NIST CURVE:/ {
        sub(/^.*NIST CURVE:[[:space:]]*/, "")
        print "CURVE_NIST=" $0
    }
')

KEY_ALGORITHM=$(printf '%s\n' "$KEY_INFO" \
    | sed -n 's/^ALGORITHM=//p' | head -n 1)

KEY_SIZE=$(printf '%s\n' "$KEY_INFO" \
    | sed -n 's/^SIZE=//p' | head -n 1)

CURVE_OID=$(printf '%s\n' "$KEY_INFO" \
    | sed -n 's/^CURVE_OID=//p' | head -n 1)

CURVE_NIST=$(printf '%s\n' "$KEY_INFO" \
    | sed -n 's/^CURVE_NIST=//p' | head -n 1)

# Signaturalgorithmus des Zertifikats
SIGNATURE_ALGORITHM=$(openssl x509 -in "$CERT" -noout -text \
    | awk '/Signature Algorithm:/ {
        sub(/^.*Signature Algorithm:[[:space:]]*/, "")
        print
        exit
    }')

# Ergebnisse anzeigen
echo
echo "TLS-ZERTIFIKAT - AUFGABE 3b"
echo "========================================"

printf 'Datei:                          %s\n' "$CERT"
printf 'Subject (Inhaber):              %s\n' "${SUBJECT:-Nicht ermittelt}"
printf 'Issuer (Aussteller):            %s\n' "${ISSUER:-Nicht ermittelt}"
printf 'Beginn (notBefore):             %s\n' "${NOT_BEFORE:-Nicht ermittelt}"
printf 'Ende (notAfter):                %s\n' "${NOT_AFTER:-Nicht ermittelt}"
printf 'Subject Alternative Name:       %s\n' "$SAN"
printf 'Öffentliches Schlüsselverfahren: %s\n' "${KEY_ALGORITHM:-Nicht ermittelt}"
printf 'Schlüsselgröße:                 %s\n' "${KEY_SIZE:-Nicht ausgewiesen}"

if [[ -n "$CURVE_OID" || -n "$CURVE_NIST" ]]; then
    printf 'Elliptische Kurve:              %s %s\n' \
        "${CURVE_OID:-}" "${CURVE_NIST:+($CURVE_NIST)}"
else
    echo "Elliptische Kurve: Nicht zutreffend oder nicht ausgewiesen"
fi

printf 'Signaturalgorithmus:            %s\n' \
    "${SIGNATURE_ALGORITHM:-Nicht ermittelt}"

echo "========================================"
echo "Ende der Zertifikatsanalyse."
