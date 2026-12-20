# Fork distribution

The workflow builds an Apple Silicon (`arm64`) archive of the Swift server with Apple Vision OCR. It omits the optional Embacle backend and relay terminal UI. The archive is available as a GitHub Actions artifact.

## Build

In `Lospi/mirroir-mcp`, restrict the `macos-release` environment to `main` and configure required reviewers. Set the three environment secrets and three environment variables named in the signing step. Use a Developer ID Application certificate and an App Store Connect team API key.

Dispatch **Hardened macOS build** on reviewed `main`. A signed build requires every signing credential. Clear **sign** to produce a development artifact with GitHub provenance only.

## Verify

On macOS, sign in with the GitHub CLI (`gh auth login`) and download and unzip the workflow artifact. Run the verifier from a trusted checkout, with a commit SHA and Apple Team ID you obtained independently.

```sh
scripts/verify-hardened.sh mirroir-macos.tar.gz REVIEWED_COMMIT APPLE_TEAM_ID
```

The verifier checks GitHub provenance for the reviewed commit and the named workflow, then checks the extracted executable's Developer ID signature, Team ID, and Apple notarization ticket. A standalone executable relies on an online Apple notarization check. Compare the printed SHA-256 digest with `shasum -a 256` of the executable you plan to install and run.
