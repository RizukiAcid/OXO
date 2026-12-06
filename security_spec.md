# Security Specification — OXO Online PvP Firestore Rules

## 1. Data Invariants

1. **Path & Room Key Binding**: Every `/pvp_rooms/{roomCode}` single-document operation (`get`, `create`, `update`, `delete`) must have an ID matching `^[A-Z0-9]{6}$` and `incoming().roomCode == roomCode` on writes.
2. **Scoped Room Browser Listing (`allow list`)**: Clients may list `/pvp_rooms` ONLY when querying non-active rooms (`existing().status == 'waiting' || existing().status == 'closed'`). Unfiltered collection scraping or listing active `'connected'` matches is rejected by the rule engine.
3. **Unused-Only Room Deletion (`allow delete`)**: Clients may delete a room document ONLY if `isValidRoomCode(roomCode)` holds AND the room is unused (`existing().status == 'waiting' || existing().status == 'closed'` or an abandoned `'connected'` session idle for more than 15 minutes: `request.time.toMillis() - existing().updatedAt > 900000`). Active live matches cannot be deleted.
4. **Strict Schema & Volumetric Bounds**: Every `create` and `update` must pass `isValidPvpRoom(incoming(), roomCode)` enforcing `hasAll` and `hasOnly` on the 9 schema keys, with strict `.size()` limits (`eventPayload <= 4096` chars, `hostSessionId <= 64` chars).
5. **Host Session Immutability**: `hostSessionId` and `roomCode` are immutable once a room document is created (`incoming().hostSessionId == existing().hostSessionId`).
6. **Monotonic Sequence Counter**: Updates must increment or preserve `seq` (`incoming().seq >= existing().seq`) and only modify allowed state fields (`status`, `variant`, `guestSessionId`, `lastSenderId`, `seq`, `eventPayload`, `updatedAt`).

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
10. **Unfiltered Collection Scraping**: Querying `collection(db, 'pvp_rooms')` without restricting `status` to `'waiting'` / `'closed'` -> Rejected (`existing().status == 'waiting' || existing().status == 'closed'`).
11. **Deleting an Active Match**: Calling `deleteDoc` on a `'connected'` room with recent gameplay activity -> Rejected (`request.time.toMillis() - existing().updatedAt <= 900000`).
12. **Arbitrary Collection Write**: Writing to `/users/123` -> Rejected by default-deny catch-all.
