# Local stdio mode

Set your MCP command to the absolute path of `scripts/local-only.sh` with a single argument, the absolute path of the trusted built executable. The wrapper starts from your home directory. It forces local OCR for screen descriptions, disables registry update checks and uses macOS sandbox-exec to deny direct network operations by the server and its children. It accepts no server flags or subcommands. An unavailable or rejected sandbox fails the launch.

This depends on the deprecated macOS sandbox-exec utility. Test it again after OS changes. It does not remove remote code from the binary, restrict other processes such as your MCP client or the mirrored iPhone, or prevent data from reaching the model through stdio. Do not configure remote targets, external helpers or separate background services. Setting the environment variable alone suppresses update checks and selects local OCR without applying the network sandbox.
