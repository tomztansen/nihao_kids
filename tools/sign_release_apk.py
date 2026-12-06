"""Sign a direct-download APK and check both Android release artifacts."""

import hashlib
import os
from pathlib import Path
import re
import ssl
import subprocess
import sys
from tempfile import TemporaryDirectory


LEGACY_SHA256 = '203f0a788014180cf19effa47a26fd3ef7b75043c9510954cb67c4b39619629d'
ANDROID_DIR = Path(__file__).resolve().parents[1] / 'android'


def verify_apk_signer(apksigner, apk, sdk, expected):
    output = subprocess.check_output([
        *apksigner, 'verify', '--print-certs', '--min-sdk-version', str(sdk),
        '--max-sdk-version', str(sdk), apk,
    ], text=True)
    signers = re.findall(
        r'^Signer (?:#\d+|\(minSdkVersion=(\d+), maxSdkVersion=(\d+)\)) '
        r'certificate SHA-256 digest: ([0-9a-f]{64})$', output, re.MULTILINE,
    )
    fingerprints = [digest for low, high, digest in signers
                    if not low or int(low) <= sdk <= int(high)]
    if fingerprints != [expected]:
        raise SystemExit(f'Unexpected APK signing certificate on API {sdk}: {fingerprints}')


def sign_release(jar, apk, aab):
    jdk_bin = Path(os.environ['JAVA_HOME']) / 'bin'
    cert = (ANDROID_DIR / 'upload-certificate.pem').read_text()
    current = hashlib.sha256(ssl.PEM_cert_to_DER_cert(cert)).hexdigest()
    subprocess.run([jdk_bin / 'jarsigner', '-verify', aab], check=True, stdout=subprocess.DEVNULL)
    aab_certs = subprocess.check_output([jdk_bin / 'keytool', '-printcert', '-rfc', '-jarfile', aab],
                                        text=True)
    pems = re.findall(r'-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----',
                      aab_certs, re.DOTALL)
    if len(pems) != 1 or ssl.PEM_cert_to_DER_cert(pems[0]) != ssl.PEM_cert_to_DER_cert(cert):
        raise SystemExit('AAB does not carry the expected upload certificate')

    apksigner = [jdk_bin / 'java', '-jar', jar]
    with TemporaryDirectory(dir=apk.parent) as temp:
        rotated = Path(temp) / apk.name
        subprocess.run([
            *apksigner, 'sign', '--lineage', ANDROID_DIR / 'apk-signing-lineage.bin',
            '--rotation-min-sdk-version', '33', '--v4-signing-enabled', 'false',
            '--ks', os.environ['NIHAO_LEGACY_STORE'], '--ks-type', 'PKCS12',
            '--ks-key-alias', 'nihaokids',
            '--ks-pass', 'env:NIHAO_LEGACY_PASSWORD', '--next-signer',
            '--ks', os.environ['NIHAO_RELEASE_STORE'], '--ks-type', 'PKCS12',
            '--ks-key-alias', 'nihao-release',
            '--ks-pass', 'env:NIHAO_RELEASE_PASSWORD', '--out', rotated, apk,
        ], check=True)
        subprocess.run([*apksigner, 'verify', rotated], check=True)
        for sdk in (21, 24, 32):
            verify_apk_signer(apksigner, rotated, sdk, LEGACY_SHA256)
        verify_apk_signer(apksigner, rotated, 33, current)
        os.replace(rotated, apk)
    print('Verified APK signature rotation and AAB upload certificate.')


if __name__ == '__main__':
    sign_release(*(Path(arg) for arg in sys.argv[1:]))
