# ส่งต่องาน: ผีใหญ่ "เสือสมิง" (Saming) — ชุด "ดุกว่านี้" รอบ 2

> อ่าน `CLAUDE.md` + `GEMINI.md` (หัวข้อ 0 กฎความปลอดภัยบัญชี) ก่อนเริ่มทุกครั้ง

## กฎที่ห้ามละเมิด

- **เกม live มีคนเล่นหลักพัน**: ห้าม Publish / อัปโหลด / เขียน DataStore จนกว่าเจ้าของ (queue966) สั่งเองชัดๆ เทสใน Studio Play เท่านั้น
- **บัญชีโดนเตือนจาก Roblox แล้ว 1 ครั้ง**:
  - ห้ามมีเลือด อวัยวะ บาดแผล ศพมีบาดแผล
  - เอฟเฟกต์สีแดงที่มีอยู่ห้ามแรงขึ้น
  - ความดุมาจากแรงกระแทก เสียง แสง จังหวะ เท่านั้น
- ห้าม commit จนกว่าเจ้าของสั่ง
- `src/lobby/dev/DevCommand.luau` มีงานค้างของเจ้าของ ห้ามเขียนทับ
- ห้ามแตะหรือ publish `PumpLotTrailer.rbxl`
- ฉากเสือ "จัดไว้ตายตัว" ไม่ไล่ตามผู้เล่นรายคน (เจ้าของสั่ง: กันบั๊กตอนหลายคน)
- ร่องรอยที่ค้างทั้งคืน:
  - อยู่ใน `Workspace.SamingDamage` ฝั่ง server ล้างที่ `Saming.ResetNight()` (เรียกจาก `AnomalyManager.NewNight`)
  - ผีใหญ่ตัวเดิมไม่มาซ้ำในคืนเดียว
- ห้ามแตะของที่กติกาและผีตัวอื่นใช้: กล่องชนหรือ prompt ของแผง (ShutterDoor), เชือก, สะพานไฟ, ระบบไฟ, ศาล

## ไฟล์หลัก

| ไฟล์ | หน้าที่ |
|---|---|
| `src/server/SamingEvent.luau` | ไทม์ไลน์ฉากทั้งหมดฝั่ง server ยิง FX ผ่าน `Remotes.BigFX` ชื่อ `"sm_*"` |
| `src/client/SamingFX.client.luau` | เอฟเฟกต์ภาพ/เสียงทั้งหมด (handler `fxRemote.OnClientEvent` เป็น if-chain ตาม `kind`) |
| `src/server/BigEvents.luau` | ส่ง `h` (groundAt, shutterClosed, lightsOn, ...) ให้ `SamingEvent.Run` |
| `src/server/CoreLoop.luau` | ctx (`notice`, `openShutter`) **อยู่ที่ขีดจำกัด 200 local: เพิ่มได้แค่ field ในตาราง ห้ามเพิ่ม local** |

## สถานะตอนนี้

### เสร็จแล้วและเทสผ่านแล้ว (Studio Play, ผู้เล่น 1 คน, ไม่มี error)

**ตัวเสือและฉากหลัก**
- ตัวเสือขยาย 2 เท่า (`SIZE = 2`, `CLAW = 1.5`) client อ่าน group attribute `"Scale"`
- ตาลอดช่องไม้ระแนง: มองตรงไม่เกิน 35° ใช้ตาปลอมในช่องไม้ มองเฉียงกว่านั้นเปิดแสงตาบนตัวเสือแทน

**ชุดดุดันรอบ 1**
1. วิ่งอ้อมเพิง 3/4 รอบ (Mode `"rush"`) ฝีเท้าหนักจาก `heavyStep` ในส่วนท่ากระดูก
2. พุ่งชนผนังขวา ตามด้วยคำรามจนหูอื้อ (`sm_ram`, `sm_deafen`) ผนังบุบค้าง (`ramDent`)
3. ชนผนังหลัง
4. ผนังไม้ระแนง: หูอื้อ → `sm_frenzy` → `sm_plank` (ไม้หักค้าง: `brokenPlank`) → `sm_paw` → ฉีกสังกะสี (`sm_tear`)
5. หลังคา → เสียงพี่ชายเรียกชื่อ → บุกแผง
6. จุดพีค: หมอบมุดหัวลอดใต้แผง (`sm_headin`) ใช้มุม `rear` ติดลบ และ client เงยคอชดเชยเมื่อ `rear < -0.25`

**ผลเทสรอบ 1:** ช่วงหลบยาว 73.6 วิ, รอบโดนจับกลางช่วงพุ่งชนยังลากออกไปฟื้นนอกร้านได้ปกติ

### รอบ 2 "ดุกว่านี้": ฝั่ง server เขียนเสร็จ (lint + typecheck ผ่าน) แต่ยังไม่ได้เทส

- **ชนผนังหลังรัว 3 ครั้ง:** `ram(..., 3, true)` ครั้งสุดท้ายงับแผ่นกระชากหลุด
  - `ripPanel` ซ่อน `TinWallPanel` ที่ x -6, z 28.4 (Transparency 1, CastShadow false) **คง CanCollide ไว้เป็นกำแพงล่องหน**
  - คืนสภาพใน `ResetNight` ผ่านตาราง `hiddenParts`
- **ขาทะลุหลังคา:** ยิง `sm_stomp` แล้วอีก 0.9 วิตามด้วย `sm_legin` ที่จุดใต้อกเสือ
  - `roofBreach` วางแผ่นสังกะสีห้อย + `ClawHole` ค้างทั้งคืน
- **แผงบู้บี้:** `batterShutter(door, x)` วางชิ้น `ShutterDent` + `ClawTear` บนผิวในแผง เชื่อมด้วย WeldConstraint (ไม่ anchor, Massless)
- **ตัดเวลา:** pause หลังวิ่ง 1.6→1.2, pause หลังเสียงพี่ชาย 1.6→1.0

### ยังไม่ได้ทำ (ฝั่ง client ใน `SamingFX.client.luau`)

ตอนนี้ event ใหม่เหล่านี้ยังไม่มี handler เกมไม่พัง (if-chain แค่ข้าม) แต่จะไม่มีภาพหรือเสียง

1. **`sm_ram` (a = จุดชนผิวใน, b = inward, c = แรง 0..1):** ส่ง `c` เข้า `ramFX` ให้ครั้งหลังแรงกว่า (dent amount, Shake, จำนวนขวด) และใส่ **FOV punch**
   - ฟังก์ชันใหม่ `fovPunch(amount)`: `Camera.FieldOfView` +amount ใน ~0.06 วิ แล้วคืนใน ~0.35 วิ
   - จำค่าเดิมไว้ กดซ้อนไม่ให้ค่าเลื่อน
   - ใช้ใน `ramFX`, `headIn`, `deafen` และฉากขาทะลุด้วย
2. **`sm_ripwall` (a = Instance แผ่นผนัง, b = inward):**
   - Clone แผ่นนั้นในเครื่อง บังคับ Transparency 0, Anchored, CanCollide/CanQuery/CanTouch false
   - Tween ปลิวออกไปข้างนอก (ทิศ `-b`) หมุนคว้าง ~0.8 วิ แล้วจางหาย
   - เสียง: `ID.tear` ดัง + `ID.flex` + คำราม `ID.snarl` + Shake แรง + `fovPunch`
3. **`sm_stomp` (a = จุดบนหลังคา):** `ShopFX.RoofSlam(a, 1.2)`, เสียง `ID.creak` และ `ID.flex` ต่ำ, ฝุ่นร่วงจากเพดาน (`ShopFX.Dust` ที่ `CEIL`), `ShopFX.Swing`, หลอดไฟกะพริบ
4. **`sm_legin` (a = จุดทะลุที่ระดับเพดาน):**
   - สร้างขาหน้าแบบชิ้นส่วนเรียบง่าย สีขนเข้ม (14, 11, 9) เหมือน `pawAt`: ท่อนแขน + ท่อนปลาย + อุ้งเท้า (ใช้ `pawAt` ได้)
   - ขนาดคูณ `clawScale()` ห้อยลงจากเพดานจนปลายอุ้งเท้าอยู่ราว y 8 (เหนือหัวผู้เล่นนิดหนึ่ง)
   - ตะปบกวาดซ้ายขวา ~2 วิ แล้วดึงกลับขึ้นไป
   - ระหว่างนั้นมีเศษสังกะสีชิ้นเล็กร่วง (Tween ลงพื้น ไม่ใช้ physics), ฝุ่น, คำรามระยะใกล้, Shake, `fovPunch`
   - server วาง `roofBreach` หลังยิง event 0.2 วิ
5. **บ้านคราง:** ใน `onBigEvent` ตอนเริ่ม (`token == my`) ให้วนลูปทุก 5–9 วิ ระหว่าง Mode เป็น rush/prowl/eyes/roof/mimic/stalk
   - เล่นเสียง `ID.creak` ต่ำที่ตำแหน่งเสาแบบสุ่ม (x ±15, y 8, z 8..28)
   - ฝุ่นเล็กน้อย + `ShopFX.Swing(0.8)`

## วิธีเทส (Roblox Studio MCP)

**ใช้ instance ไหน**
- ใช้ instance ชื่อ "ปั๊ม_ล็อต" (placeId 114125276809667) หา id จาก `list_roblox_studios`
- Rojo พอร์ต 34872 ต้องมีการเชื่อมต่อสถานะ ESTABLISHED 2 อัน
- ก่อนเทส เช็คว่าโค้ดเข้า Studio แล้วด้วย `Source:find(...)` ใน Edit
- แก้โค้ดแล้วต้อง Stop/Start Play ใหม่ทุกครั้ง

**เตรียมร้าน**
1. Server: รอผู้เล่น แล้ว `ReplicatedStorage:SetAttribute("TestMode", true)` + `ServerStorage.DevDecision:Fire("shopready")`
2. Client: ยิง `Remotes.Cutscene:FireServer("skip")` ทุก 1 วิ จน `Remotes:GetAttribute("ShopOpen") == true`
3. Client: ปิดแผงด้วย `RejectRope.RejectCustomerPrompt` และดับไฟด้วย `CutoutSwitch.BreakerPrompt`
   - ทำด้วย `InputHoldBegin`/`InputHoldEnd` โดยต้องตั้ง `Camera.CameraType = Scriptable` แล้วเล็งกล้องไปที่ prompt ก่อน
   - เช็คผล: `ShutterOpen == false`, `ReplicatedStorage:GetAttribute("BreakerOn") == false`

**เริ่มเสือ:** Server `DevDecision:Fire("big:Saming")`

**เก็บผล**
- Client: เก็บ log `BigFX` ใส่ attribute ของ LocalPlayer
- Console: ดูบรรทัด `เสือสมิง: ช่วงหลบยาว X วิ` และ `รอดจากผีใหญ่`

**รอบโดนจับ:** เปิดไฟทิ้งไว้ ต้องจับได้ แล้วผู้เล่นลุกขึ้นนอกร้าน (z ~4.2) WalkSpeed คืน แผงเปิด

**ต้องเช็คเพิ่มในรอบ 2**
- แผ่นผนังหายจริง แต่เดินทะลุช่องนั้นไม่ได้ (กำแพงล่องหน)
- ชิ้น `ShutterDent`/`ClawTear` ขยับไปกับแผงตอนเปิด-ปิดจริง (server tween `Position` ของแผง) ถ้าไม่ตาม ให้เปลี่ยนวิธี
- เริ่มคืนใหม่แล้ว (`AnomalyManager.NewNight`) ผนังกลับมา และ `SamingDamage` ถูกล้าง
- ช่วงหลบควรอยู่ราว 75–78 วิ ถ้ายาวเกินให้ตัดช่วงรอ ไม่ตัดฉาก

**ข้อจำกัดเรื่องภาพ:**
- ตอนดับไฟในร้านมืดมาก และหน้าต่าง Studio มักถูกย่อ ทำให้ `screen_capture` ได้จอเทาหรือดำ
- ตรวจด้วยตัวเลขแทน (ตำแหน่ง Muzzle/กระดูกเทียบผนัง x ±16.2, แผง z 8.2, เพดาน ~11.7)
- ถ้าเจ้าของเปิด Play อยู่ อย่า Stop/Start แทรก

**Lint:** ดูคำสั่งใน `C:\Users\ZeroOne\.claude\CLAUDE.md` (rojo sourcemap → luau-lsp analyze, selene)

## ไอเดียที่เจ้าของยังไม่ได้เลือก (อย่าทำเองถ้าไม่สั่ง)

- สมิงสวมร่างเพื่อน (ร่างหน้าตาเหมือนผู้เล่นยืนนอกช่องไม้เรียกชื่อ)
- ปุ่ม "ขานรับ"
- หัวห้อยลงจากรูหลังคา
- วิทยุเปิดเอง
- อาละวาดลานหน้าร้าน
