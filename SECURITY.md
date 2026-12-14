# Security Policy

## Reporting a Vulnerability or False Positive
- All source code for **Chimera Deployment Suite** is open and located in `src/ChimeraSuite/`.
- Official releases are compiled directly from this repository using **GitHub Actions** (`.github/workflows/build-release.yml`).
- Chimera binaries (`strings.dll`) are downloaded directly from **[SnowyMouse/chimera](https://github.com/SnowyMouse/chimera/releases)** with **SHA-256 verification**.

If you discover a security issue or an antivirus false positive, please open an [Issue](https://github.com/TheSanboxx/chimera-deployment-suite/issues).
