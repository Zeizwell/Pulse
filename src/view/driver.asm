; PAGE_DRIVER in window 2. No direct access to card ports or track buffers.
    module Drv
MinusX equ 20
ButtonWidth equ 3
ValueX equ MinusX+ButtonWidth
ValueWidth equ 6
PlusX equ ValueX+ValueWidth
StepWidth equ 2*ButtonWidth+ValueWidth
Tab db 0
Message dw 0
Open
    xor a
    ld (Message),a
    ld (Message+1),a
    ld a,(Format)
    cp FMT_XM
    jr z,.digital
    cp FMT_S3M
    jr z,.digital
    cp FMT_MOD
    jr nz,.ay
    ld a,(DriverChannels)
    cp 5
    jr nc,.digital
    xor a
    jr .store
.ay
    ld a,(Format)
    or a
    jr z,.store
    ld a,2
    jr .store
.digital
    ld a,1
.store
    ld (Tab),a
    ret

; Tabs have the same hitboxes as their highlighted captions.
Click
    ld hl,0
    ld (Message),hl
    ld hl,(SV_MOUSE_COL)
    ld a,h
    cp 8
    jr nz,.body
    ld a,l
    cp 59
    jr c,.tab
    cp 62
    ret nc
    xor a
    ld (DriverActive),a
    ret
.tab
    sub 2
    ret c
    ld b,0
.step
    cp 11
    jr c,.select
    sub 11
    inc b
    jr .step
.select
    cp 10
    ret nc
    ld a,b
    cp 5
    ret nc
    ld (Tab),a
    ret
.body
    cp 30
    jr nz,.tabBody
    ld a,l
    sub 42
    cp 3
    ret nc
    ld a,DRV_RESET
    ld hl,ResetOk
    jp Command
.tabBody
    ld a,(Tab)
    cp 4
    jr nz,.audio
    ld a,h
    cp 24
    ret nz
    ld a,l
    sub 3
    cp 9
    ret nc
    ld hl,Checked
    jp Report
.audio
    cp 2
    ret nc
    ld a,h
    cp 27
    jr nz,.preset
    ld a,l
    sub 51
    cp 8
    ret nc
    ld a,DRV_SAVE
    ld hl,Saved
    jp Command
.preset
    cp 12
    jr nz,.control
    ld a,(Tab)
    or a
    ret nz
    ld a,l
    sub 14
    ret c
    cp 40
    ret nc
    ld de,0
.next
    cp 10
    jr c,.pick
    sub 10
    inc e
    jr .next
.pick
    cp 9
    ret nc
    ld a,DRV_PRESET
    ld hl,Applied
    jp Command
.control
    ld ix,Knobs
.find
    ld a,(ix+0)
    or a
    ret z
    cp h
    jr nz,.more
    call Visible
    jr z,.match
.more
    ld de,KnobSize
    add ix,de
    jr .find
.match
    ld a,l
    sub MinusX
    cp ButtonWidth
    jr c,.change
    sub PlusX-MinusX
    cp ButtonWidth
    ret nc
.change
    call ReadKnob
    jp nz,Failed
    ld c,(ix+8)
    ld b,(ix+9)
    ld a,(SV_MOUSE_COL)
    cp PlusX
    jr nc,.up
    or a
    sbc hl,bc
    ld e,(ix+4)
    ld d,(ix+5)
    call SignedCompare
    jr nc,.write
    ex de,hl
    jr .write
.up
    add hl,bc
    ld e,(ix+6)
    ld d,(ix+7)
    call SignedCompare
    jr c,.write
    ex de,hl
.write
    ex de,hl
    call Tag
    ld a,DRV_SET
    call Pulse_Driver
    jr nz,Failed
    ld hl,Applied
    jr Report
SignedCompare
    ld a,h
    xor d
    jp p,.same
    ld a,h
    add a,a
    ret
.same
    ld a,l
    sub e
    ld a,h
    sbc a,d
    ret
Command
    push hl
    call Pulse_Driver
    pop hl
    jr z,Report
Failed
    ld hl,NoReply
Report
    ld (Message),hl
    ret
Applied db "Applied",0
Saved db "Saved",0
ResetOk db "Peak reset",0
Checked db "Boot status read",0
NoReply db "Command failed",0

Draw
    ld a,(DriverDirty)
    or a
    jr nz,.full
    ld a,(SV_FRAMES)
    ld hl,DriverLast
    sub (hl)
    cp 25
    ret c
    jp Stats
.full
    xor a
    ld (DriverDirty),a
    ld d,high TextBase+7
.row
    ld e,0
    ld bc,64*256+AttrPanel
    call Spaces
    inc d
    ld a,d
    cp high TextBase+36
    jr c,.row
    ld hl,Tabs
    ld de,TextBase+8*256+2
    ld b,0
.tabs
    ld c,AttrButton
    call PutStr
    inc hl
    inc e
    inc b
    ld a,b
    cp 5
    jr c,.tabs
    ld e,59
    ld c,AttrPanel
    call PutStr
    ld a,(Tab)
    cp 2
    jr c,.sound
    call z,Ay
    ld a,(Tab)
    cp 3
    call z,System
    ld a,(Tab)
    cp 4
    call z,Firmware
    jr .footer
.sound
    call Sound
.footer
    call StepTiles
    xor a
    call DriverTiles
    ld hl,(Message)
    ld a,h
    or l
    jr z,.labels
    ld de,TextBase+27*256+3
    ld c,PanelPaper+InkFile
    call PutStr
.labels
    ld hl,Footer
    call Lines
    jp Stats
Tabs db "  Paula   ",0," Digital  ",0,"    AY    ",0,"  System  ",0," Firmware ",0," X ",0
Footer
    db 30,3,"       Clock      Temp   Max   Load    Max      Late",0
    db 31,3,"RP-GS  ------     --     --    -----   -----    -----",0
    db 32,3,"RP-AY  ------     --     --    -----   -----    -----",0,0
Lines
    ld a,(hl)
    or a
    ret z
    add a,high TextBase
    ld d,a
    inc hl
    ld e,(hl)
    inc hl
    ld c,AttrPanel
    call PutStr
    inc hl
    jr Lines

Sound
    ld a,(Tab)
    or a
    jr nz,.knobs
    ld hl,ModeTag
    ld a,DRV_GET
    call Pulse_Driver
    ld a,#ff
    jr nz,.mode
    ld a,(hl)
.mode
    ld (Mode),a
    ld de,TextBase+12*256+3
    ld hl,Presets
    ld c,AttrPanel
    call PutStr
    inc hl
    ld e,14
    ld b,0
.buttons
    ld c,AttrButton
    call PutStr
    inc hl
    inc e
    inc b
    ld a,b
    cp 4
    jr c,.buttons
    ld a,(Mode)
    cp 4
    jr nz,.knobs
    call PutStr
.knobs
    ld ix,Knobs
.loop
    ld a,(ix)
    or a
    jr z,.save
    call Visible
    call z,DrawKnob
    ld de,KnobSize
    add ix,de
    jr .loop
.save
    ld de,TextBase+27*256+51
    ld hl,SaveText
    ld c,AttrButton
    jp PutStr
Mode db 0
ModeTag db "MODE"
Presets db "Preset",0,"  Clean  ",0,"  A500   ",0,"  A1200  ",0,"  Hi-Fi  ",0,"Custom",0
SaveText db "  Save  ",0
; Only Paula has the preset strip. Clear its bevels on every other tab.
StepTiles
    ld a,(Tab)
    add a,high DriverMap+2
    ld h,a
    ld l,128
    ld de,DriverMap+256+2
    ld bc,60
    ldir
    ; Save on the two audio tabs, Check on Firmware.
    ld a,(Tab)
    ld hl,DriverMap+#794
    cp 2
    jr nc,.save
    ld hl,DriverMap+#780
.save
    ld de,DriverMap+(27-7)*256+50
    ld bc,10
    ldir
    ld hl,DriverMap+#794
    cp 4
    jr nz,.check
    ld hl,DriverMap+#78a
.check
    ld de,DriverMap+(24-7)*256+2
    ld bc,10
    ldir
    ld hl,DriverMap+256+128
    ld bc,40
    ld a,(Tab)
    or a
    jr z,.strip
    ld hl,DriverMap+#880
.strip
    ld de,DriverMap+(12-7)*256+14
    ldir
    ld a,(Tab)
    or a
    jr nz,.knobs
    ld a,(Mode)
    cp 4
    jr nc,.knobs             ; Custom or no reply
    add a,a
    ld b,a
    add a,a
    add a,a
    add a,b
    add a,14
    ld e,a                   ; same row, 10 map bytes per preset
    ld hl,DriverMap+#880+40
    ld bc,10
    ldir
.knobs
    ld ix,Knobs
.row
    ld a,(ix)
    or a
    ret z
    add a,high DriverMap-7
    ld d,a
    ld e,MinusX
    ld hl,DriverMap+128+StepWidth
    ld a,(Tab)
    cp 2
    jr nc,.copy
    call Visible
    jr z,.show
    ; Paula and Digital share rows 14 and 16.
    ld a,(ix+1)
    or a
    jr nz,.next
    jr .copy
.show
    ld hl,DriverMap+128
.copy
    ld bc,StepWidth
    ldir
.next
    ld de,KnobSize
    add ix,de
    jr .row
Visible
    ld a,(ix+1)
    cp 2
    ret z
    ld a,(Tab)
    cp (ix+1)
    ret
Tag
    push ix
    pop hl
    ld bc,10
    add hl,bc
    ret
ReadKnob
    call Tag
    ld a,DRV_GET
    push ix
    call Pulse_Driver
    pop ix
    ret nz
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    xor a
    ret
DrawKnob
    ld a,(ix)
    add a,high TextBase
    ld d,a
    ld e,3
    ld l,(ix+2)
    ld h,(ix+3)
    ld c,AttrPanel
    call PutStr
    ld e,MinusX
    ld c,AttrButton
    ld hl,Minus
    call PutStr
    ld e,PlusX
    ld hl,Plus
    call PutStr
    ld e,ValueX
    ld bc,ValueWidth*256+AttrTrackValue
    call Spaces
    push de
    call ReadKnob
    pop de
    ld e,ValueX
    ld c,AttrTrackValue
    jr z,.number
    ld hl,Missing
    call PutStr
    jr .center
.number
    bit 7,h
    jr z,.value
    xor a
    sub l
    ld l,a
    ld h,0
    ld a,'-'
    call PutCh
.value
    call Number
    ld a,(ix+6)
    cp 100
    jr nz,.center
    ld a,'%'
    call PutCh
.center
    ld a,PlusX
    sub e
    srl a
    ret z
    ld b,0
    ld c,a
    ld h,d
    dec e
    ld l,e
    add a,e
    ld e,a
    push bc
    ld a,l
    sub ValueX-1
    ld c,a
    lddr
    pop bc
    ld e,ValueX
    ld b,c
    ld c,AttrTrackValue
    jp Spaces
Minus db " - ",0
Plus db " + ",0
Missing db "--",0
Knobs
    db 14,0
    dw Stereo,0,100,5
    db "STER"
KnobSize equ $-Knobs
    db 16,0
    dw Ramp,0,1,1
    db "RAMP"
    db 18,0
    dw Compressor,0,1,1
    db "COMP"
    db 14,1
    dw LowPass,0,20000,500
    db "PCLP"
    db 16,1
    dw HighPass,0,20000,10
    db "PCHP"
    db 21,2
    dw Master,0,100,1
    db "MAST"
    db 23,2
    dw Bass,-12,12,1
    db "BASS"
    db 25,2
    dw Treble,-12,12,1
    db "TREB",0
Stereo db "Stereo",0
Ramp db "Ramp",0
Compressor db "Compressor",0
LowPass db "Low pass Hz",0
HighPass db "High pass Hz",0
Master db "Master",0
Bass db "Bass dB",0
Treble db "Treble dB",0

Ay
    ld hl,.labels
    call Lines
    ld de,TextBase+14*256+24
    ld a,(AY_FX_Ver)
    call Version
    ld de,TextBase+16*256+24
    ld a,(AY_FX_Ver+1)
Version
    ld c,InkTitleInfo
    or a
    jr nz,.show
    ld hl,Missing
    jp PutStr
.show
    ld l,a
    ld h,0
    jp Number
Ay.labels db 12,3,"RP-AY",0,14,3,"FX #FF version",0,16,3,"FX #FE version",0,0
System
    ld hl,.labels
    call Lines
    ld a,DRV_STATS
    call Pulse_Driver
    ret nz
    ld de,12
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld de,TextBase+14*256+24
    ld c,InkTitleInfo
    jp Number
.labels db 12,3,"RP-GS",0,14,3,"Output Hz",0,0
Firmware
    ld hl,.labels
    call Lines
    ld a,DRV_INFO
    call Pulse_Driver
    jr z,.records
    ld hl,0
    ld (Message),hl
    ld hl,.fallback
    ld de,TextBase+21*256+3
    ld c,PanelPaper+InkFile
    call PutStr
    ld hl,GS_Ver+1
    ld de,TextBase+14*256+16
    ld c,InkTitleInfo
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    or h
    jp nz,Number
    ld hl,Missing
    jp PutStr
.records
    ld d,high TextBase+14
    ld b,3
.record
    push bc
    push hl
    ld e,16
    ld c,InkTitleInfo
    call .version
.status
    pop hl
    push hl
    ld bc,4
    add hl,bc
    ld e,39
    ld bc,16*256+InkTitleInfo
.copy
    ld a,(hl)
    or a
    jr z,.end
    call PutCh
    inc hl
    djnz .copy
.end
    pop hl
    ld bc,20
    add hl,bc
    inc d
    inc d
    pop bc
    djnz .record
    ret
.version
    push hl
    pop ix
    ld a,(ix+3)
    or (ix+2)
    jr nz,.long
    ld l,(ix)
    ld h,(ix+1)
    ld a,h
    or l
    jp nz,Number
    ld hl,Missing
    jp PutStr
.long
    ld a,'#'
    call PutCh
    ld b,4
.hex
    ld a,(ix+3)
    rrca
    rrca
    rrca
    rrca
    call .nibble
    ld a,(ix+3)
    call .nibble
    dec ix
    djnz .hex
    ret
.nibble
    and 15
    cp 10
    jr c,.dec
    add a,'A'-'0'-10
.dec
    add a,'0'
    jp PutCh
.labels db 12,3,"Device       Current                Boot status",0
    db 14,3,"RP-GS",0,16,3,"RP-AY",0,18,3,"CPLD",0
    db 24,3,"  Check  ",0,0
.fallback db "Boot status unavailable",0

Stats
    ld a,(SV_FRAMES)
    ld (DriverLast),a
    ld d,high TextBase+31
    ld e,10
    ld bc,50*256+AttrPanel
    call Spaces
    ld de,TextBase+31*256+10
    ld a,DRV_STATS
    call Pulse_Driver
    jr z,.ok
    ld de,TextBase+31*256+10
    ld hl,.blank
    ld c,AttrPanel
    jp PutStr
.ok
    push hl
    pop ix
    ld de,TextBase+31*256+10
    ld c,InkTitleInfo
    ld l,(ix+16)
    ld h,(ix+17)
    ld a,(ix+18)
    ld bc,0
.mhz
    push de
    ld de,1000
    or a
    sbc hl,de
    pop de
    sbc a,0
    jr c,.clock
    inc bc
    jr .mhz
.clock
    ld h,b
    ld l,c
    ld c,InkTitleInfo
    call Number
    ld hl,.unit
    call PutStr
    ld e,21
    ld hl,.temps
    ld c,AttrPanel
    call PutStr
    ; The PC DLL has no hardware block timings.
    ld a,(ix+8)
    or (ix+9)
    or (ix+10)
    or (ix+11)
    jr nz,.measured
    ld e,34
    ld hl,.pending
    jp PutStr
.measured
    ld c,InkTitleInfo
    ld e,34
    ld l,(ix)
    ld h,(ix+1)
    call Percent
    ld e,42
    ld l,(ix+2)
    ld h,(ix+3)
    call Percent
    ld e,51
    ld l,(ix+4)
    ld h,(ix+5)
    ld a,(ix+6)
    or (ix+7)
    jp z,Number
    ld hl,.overflow
    jp PutStr
.blank db "------     --     --    -----   -----    -----",0
.temps db "--     --",0
.pending db "-----   -----    -----",0
.unit db "MHz",0
.overflow db ">65535",0
Percent
    call Tenths
    ld a,'%'
    jp PutCh
Number
    xor a
    jr Print
Tenths
    ld a,1
Print
    push ix
    ld ix,Digits
    ld b,5
    ld (Fraction),a
    ld a,e
    ld (StartCol),a
.digit
    push bc
    ld c,(ix)
    ld b,(ix+1)
    ld a,'0'-1
.sub
    inc a
    add hl,bc
    jr c,.sub
    or a
    sbc hl,bc
    pop bc
    inc ix
    inc ix
    push af
    ld a,(Fraction)
    inc a
    cp b
    jr nc,.write
    ld a,(StartCol)
    cp e
    jr nz,.write
    pop af
    cp '0'
    jr z,.next
    push af
.write
    pop af
    call PutCh
    ld a,b
    cp 2
    jr nz,.next
    ld a,(Fraction)
    or a
    jr z,.next
    ld a,'.'
    call PutCh
.next
    djnz .digit
    pop ix
    ret
Fraction db 0
StartCol db 0
Digits dw -10000,-1000,-100,-10,-1
    endmodule
