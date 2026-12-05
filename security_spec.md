# Security Specification — OXO Online PvP Firestore Rules

## 1. Data Invariants

1. **Path & Room Key Binding**: Every `/pvp_rooms/{roomCode}` document must have an ID matching `^[A-Z0-9]{6}$` and `incoming().roomCode == roomCode`.
2. **No Directory Scraping (`allow list: if false`)**: Clients may only `get` a specific room by its known 6-character pair-up code (`allow get: if isValidRoomCode(roomCode)`). Listing or enumerating `/pvp_rooms` is unconditionally forbidden.
3. **Strict Schema & Volumetric Bounds**: Every `create` and `update` must pass `isValidPvpRoom(incoming(), roomCode)` enforcing `hasAll` and `hasOnly` on the 9 schema keys, with strict `.size()` limits (`eventPayload <= 4096` chars, `hostSessionId <= 64` chars).
4. **Host Session Immutability**: `hostSessionId` and `roomCode` are immutable once a room document is created (`incoming().hostSessionId == existing().hostSessionId`).
5. **Monotonic Sequence Counter**: Updates must increment or preserve `seq` (`incoming().seq >= existing().seq`) and only modify allowed state fields (`status`, `variant`, `guestSessionId`, `lastSenderId`, `seq`, `eventPayload`, `updatedAt`).

## 2. The "Dirty Dozen" Payloads

1. **Invalid Room Code Path**: `roomCode = "bad-id-12345"` -> Rejected (`!isValidRoomCode`).
2. **Mismatched Room Code Field**: Path `/pvp_rooms/ABC123` with `data.roomCode = "XYZ999"` -> Rejected.
3. **Shadow / Ghost Field Injection**: Adding `"isAdmin": true` -> Rejected by `hasOnly()`.
4. **Missing Required Field**: Omitting `hostSessionId` -> Rejected by `hasAll()`.
5. **Oversized Event Payload (Denial of Wallet)**: `eventPayload` > 4096 bytes -> Rejected by `.size() <= 4096`.
6. **Invalid Status Enum**: `status = "hacked"` -> Rejected by `status in ['waiting', 'connected', 'closed']`.
7. **Invalid Variant Enum**: `variant = "chess"` -> Rejected by `variant in ['classic', 'fifo', 'relocate', 'ultimate']`.
8. **Host Hijack on Update**: Changing `hostSessionId` on an existing room -> Rejected by immutability check.
9. **Sequence Rollback Attack**: Setting `seq` lower than `existing().seq` -> Rejected by `incoming().seq >= existing().seq`.
10. **Collection Listing / Scraping**: Querying `collection(db, 'pvp_rooms')` -> Rejected (`allow list: if false`).
11. **Malformed Session ID**: `hostSessionId = "<script>"` -> Rejected by regex `^[a-zA-Z0-9_\-]+$`.
12. **Arbitrary Collection Write**: Writing to `/users/123` -> Rejected by default-deny catch-all.
