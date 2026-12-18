# Entity APIs for repro

When creating or managing entities to reproduce a bug:

1. **Primary docs:** Internal API reference for microseg v4.4  
   https://developers.internal.nutanix.com/api-reference?namespace=microseg&version=v4.4  
   Use this to understand paths, request/response schemas, and
   examples for Flow/microseg entities.

2. **Also use Uranus API files** (`seeds/uranus-api-files/`) to look
   up OpenAPI YAML and drive `curl` (or MCP) against the PC.

3. Prefer live MCP (`nutanix-v4-mcp` / `flow`) when available; otherwise
   curl with PC creds from gitignored secrets.

4. Confirm with the user before any mutating call
   (POST/PUT/PATCH/DELETE). Never paste tokens or customer data.
