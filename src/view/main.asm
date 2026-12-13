; Сменная страница #04. Входы и имена ядра только из sdk/pulse.inc.
    device ZXSPECTRUM128
    include "sdk/pulse.inc"
    include "src/ts/input.inc"
    include "src/ts/paging.inc"
    include "src/memory.inc"
    org #4000
ViewBegin
    jp Init
    jp Tick
Init
    call Pulse_Version
    cp PULSE_VERSION
    ret nz
    call MountDrive
    jp Render
Tick
    ld a,MB_LEFT
    ld hl,Clicks
    call Pulse_Mouse
    bit ME_PRESS,a
    jr nz,.mouse
    call Pulse_Key
    ret z
    call Key
    jr .update
.mouse
    call Mouse
.update
    ld (Error),a
    jp Render

Key
    cp KEY_UP
    jp z,Previous
    cp KEY_DOWN
    jp z,Next
    cp KEY_ENTER
    jp z,Open
    cp KEY_SPACE
    jp z,Toggle
    cp KEY_ESC
    jp z,Pulse_Stop
    cp KEY_HOME
    jp z,MountDrive
    cp #23                        ; D
    jp z,Drive
    cp #2b                        ; F
    jp z,FilterNext
    cp KEY_BACK
    jp z,Parent
    xor a
    ret
Mouse
    ld a,(SV_MOUSE_COL)
    cp 53
    jr c,.left
    ld a,(SV_MOUSE_ROW)
    cp 4
    jr c,.switch
    cp 6
    jp c,Parent
    cp 33
    jr nc,.none
    sub 6
    ld hl,Top
    add a,(hl)
    ld hl,Visible
    cp (hl)
    jr nc,.none
    ld hl,Selection
    cp (hl)
    jp z,Open
    ld (hl),a
.none
    xor a
    ret
.switch
    ld a,(SV_MOUSE_COL)
    cp 71
    jp c,Drive
    jp FilterNext
.left
    ld a,(SV_MOUSE_ROW)
    cp 24
    jr c,.none
    cp 28
    jr nc,.none
    ld a,(SV_MOUSE_COL)
    cp 15
    jp c,Pulse_Play
    cp 30
    jp c,Toggle
    jp Pulse_Stop

Toggle
    call Pulse_Check
    cp PS_PLAYING
    jp z,Pulse_Pause
    cp PS_PAUSED
    jp z,Pulse_Resume
    jp Pulse_Play
Previous
    ld a,(Selection)
    or a
    ret z
    dec a
    ld (Selection),a
    ld hl,Top
    cp (hl)
    jr nc,.ok
    dec (hl)
.ok xor a
    ret
Next
    ld a,(Selection)
    inc a
    ld hl,Visible
    cp (hl)
    jr nc,.ok
    ld (Selection),a
    ld hl,Top
    sub (hl)
    cp 27
    jr c,.ok
    inc (hl)
.ok xor a
    ret

Drive
    ld a,(DriveNo)
    xor 1
    ld (DriveNo),a
    call MountDrive
    cp ERR_BUSY
    jr nz,.done
    ld a,(DriveNo)
    xor 1
    ld (DriveNo),a
    ld a,ERR_BUSY
.done ret
MountDrive
    ld a,(DriveNo)
    call Pulse_Mount
Refresh
    ld (Error),a
    push af
    call Reindex
    pop af
    ret
FilterNext
    ld a,(Filter)
    inc a
    cp 5
    jr c,.set
    xor a
.set
    ld (Filter),a
    call Reindex
    xor a
    ret
Reindex
    xor a
    ld (Selection),a
    ld (Top),a
    ld (Visible),a
    ld (Scan),a
    call Pulse_Count
    ld (Total),a
.loop
    ld a,(Total)
    ld hl,Scan
    cp (hl)
    ret z
    ld a,(hl)
    call Pulse_Entry
    ret c
    ld a,(hl)
    or a
    jr z,.take
    ld a,(Filter)
    or a
    jr z,.take
    ld a,(Scan)
    call Pulse_Type
    ld hl,Filter
    cp (hl)
    jr nz,.skip
.take
    ld hl,Visible
    ld e,(hl)
    inc (hl)
    ld d,0
    ld hl,Index
    add hl,de
    ld a,(Scan)
    ld (hl),a
.skip
    ld hl,Scan
    inc (hl)
    jr .loop
Parent
    xor a
.loop
    ld (Scan),a
    call Pulse_Entry
    jr c,.root
    ld a,(hl)
    inc hl
    or a
    jr nz,.skip
    ld a,(hl)
    inc hl
    cp '.'
    jr nz,.skip
    ld a,(hl)
    inc hl
    cp '.'
    jr nz,.skip
    ld a,(hl)
    or a
    jr z,ChangeDir
.skip
    ld a,(Scan)
    inc a
    jr .loop
.root
    jp MountDrive
ChangeDir
    ld a,(Scan)
    call Pulse_Enter
    jp Refresh
IndexAt
    ld e,a
    ld d,0
    ld hl,Index
    add hl,de
    ld a,(hl)
    ret
Open
    ld a,(Visible)
    or a
    ret z
    ld a,(Selection)
    call IndexAt
    ld (Scan),a
    call Pulse_Entry
    ld a,(hl)
    or a
    jr z,ChangeDir
    inc hl
    ld de,Pending
    ld bc,63
    ldir
    ld a,(Scan)
    call Pulse_Load
    or a
    ret nz
    ld hl,Pending
    ld de,Title
    ld bc,63
    ldir
    jp Pulse_Play

; Рисуем только при изменении. Вызов Pulse_Entry восстанавливает окно 3.
Render
    SETPAGE3 PAGE_TEXT
    ld hl,#c000
    ld de,#c001
    ld bc,36*256-1
    ld (hl),0
    ldir
    ld de,#c203
    ld c,10
    ld hl,Logo
    call PutStr
    ld a,(DriveNo)
    ld hl,Drive0
    or a
    jr z,.drive
    ld hl,Drive1
.drive
    ld de,#c237
    ld c,#2f
    call PutStr
    ld a,(Filter)
    add a,a
    add a,a
    ld e,a
    ld d,0
    ld hl,Filters
    add hl,de
    ld de,#c249
    ld c,#2f
    push hl
    ld hl,FilterLabel
    call PutStr
    pop hl
    call PutStr
    ld de,#c437
    ld hl,Up
    ld c,10
    call PutStr
    call Pulse_Check
    push af
    ld hl,Classic
    bit 0,c
    jr z,.ay
    bit 1,c
    jr z,.mode
    ld hl,Trinity
    jr .mode
.ay ld hl,AyOnly
.mode
    ld de,#c21e
    ld c,5
    call PutStr
    pop af
    push af
    add a,a
    ld e,a
    ld d,0
    ld hl,States
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld de,#ca03
    ld c,12
    call PutStr
    pop af
    or a
    jr z,.buttons
    ld de,#c703
    ld c,15
    ld hl,Title
    ld b,47
    call ShortStr
.buttons
    ld de,#d903
    ld hl,PlayBtn
    ld c,#a0
    call PutStr
    call Pulse_Check
    ld hl,PauseBtn
    cp PS_PAUSED
    jr nz,.caption
    ld hl,ResumeBtn
.caption
    ld de,#d910
    ld c,#2f
    call PutStr
    ld de,#d91f
    ld hl,StopBtn
    call PutStr
    ld a,(Error)
    or a
    jr z,.rows
    add a,a
    ld e,a
    ld d,0
    ld hl,Messages
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld c,13
    ld de,#df03
    call PutStr
.rows
    ld a,(Top)
    ld (Scan),a
    ld a,#c6
    ld (Line),a
.row
    ld a,(Scan)
    ld hl,Visible
    cp (hl)
    jr nc,.end
    call IndexAt
    call Pulse_Entry
    jr c,.end
    ld c,7
    ld a,(hl)
    inc hl
    or a
    jr nz,.file
    ld c,10
.file
    ld a,(Selection)
    ld de,Scan
    ex de,hl
    cp (hl)
    ex de,hl
    jr nz,.normal
    ld c,#c0
.normal
    ld a,(Line)
    ld d,a
    ld e,55
    ld b,34
    call ShortStr
    ld hl,Scan
    inc (hl)
    ld hl,Line
    inc (hl)
    ld a,(hl)
    cp #e1
    jr c,.row
.end
    RESTPAGE3
    ret
ShortStr
    ld a,(hl)
    or a
    ret z
    call PutCh
    inc hl
    djnz ShortStr
    ret
    include "src/ts/text.asm"
Logo db "P U L S E",0
Trinity db "Trinity GS",0
Classic db "GS compatible",0
AyOnly db "AY",0
Drive0 db "  SD 1  v  ",0
Drive1 db "  SD 2  v  ",0
Filters db "ALL",0,"PT3",0,"MOD",0,"XM ",0,"S3M",0
FilterLabel db " Filter  ",0
Up db "[..]",0
States dw Empty,Ready,Playing,Paused
Empty db "Select a track",0
Ready db "Ready",0
Playing db "Playing",0
Paused db "Paused",0
PlayBtn db "   Play   ",0
PauseBtn db "  Pause   ",0
ResumeBtn db "  Resume  ",0
StopBtn db "   Stop   ",0
Messages dw Empty,BadState,DiskFail,BadFile,TooBig,NoGS,Timeout,Busy,Full
BadState db "Load a track first",0
DiskFail db "Check SD card / FAT32",0
BadFile db "Unsupported format or invalid header",0
TooBig db "File size out of range",0
NoGS db "No compatible GS for this format",0
Timeout db "GS timeout",0
Busy db "Pause AY before disk access",0
Full db "Directory truncated to 248 entries",0
Clicks ds 4,0
Title ds 63,0
Pending ds 63,0
DriveNo db 0
Error db 0
Scan db 0
Total db 0
Visible db 0
Filter db 0
Selection db 0
Top db 0
Line db 0
Index ds 248,0
    assert $ <= #8000
    savebin "build/view.bin",#4000,$-#4000
