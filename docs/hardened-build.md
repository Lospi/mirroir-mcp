# Fork distribution

Dispatch Hardened macOS build on reviewed main. Protect the macos-release environment with required reviewers and restrict it to main. Configure the six environment secrets and variables named in the signing step using a Developer ID Application certificate and App Store Connect team API key. Missing credentials stop a signed build. Unchecking sign produces an attested development artifact only. The workflow uploads a CI artifact and never publishes packages.

Download and unzip the workflow artifact. Run `scripts/verify-hardened.sh mirroir-macos.tar.gz REVIEWED_COMMIT APPLE_TEAM_ID` with independently trusted values. Check the printed digest against the extracted executable before using it. This verifies provenance, Developer ID and Gatekeeper acceptance. A raw executable cannot carry a stapled ticket, so allow online Apple verification. This workflow does not authenticate upstream npm packages or make builds reproducible.
