; Стартовая страница #02. На входе окно 3 свободно, окно 0 — ядро.
; Диск не записываем. Без подходящей секции остаются цвета из active.inc.
ThemeBuffer equ #c000
ThemeLimit equ 4096
ThemeSlots equ #9000   ; page 02, 256 bytes each, B/L/T/P at +0/32/64/96
ThemePath equ #a000    ; temporary copy of the WC panel path
ThemeLoad
    xor a
    ld (ThemeCurrent),a
    ld (ThemePending),a
    call ThemeStore
    ld a,1
    ld (ThemeCount),a
    call ThemeWC
    jr nc,.found
    xor a
    ld (Dk_Dev),a
    call ThemeRoot
    ret c
    ld hl,ThemeDir
    call ThemeFind
    ret c
    call Disk_Enter
    ret c
    ld hl,ThemeFile
    call ThemeFind
    ret c
.found
    ld a,d
    or e
    ret nz
    ld a,h
    or l
    ret z
    ld de,ThemeLimit+1
    or a
    sbc hl,de
    ret nc
    add hl,de
    push hl
    ld hl,ThemeBuffer
    ld b,ThemeLimit/512
    call Disk_Read
    pop hl
    ret c
    ld de,ThemeBuffer
    add hl,de
    ld (hl),0

    call ThemeParse
    ld a,(ThemeCurrent)
    jp ThemeRestore

ThemeRoot
    call Disk_Mount
    jr nz,.fail
    jp Disk_Root
.fail
    scf
    ret
ThemeFind
    jp Disk_Find

; Wild Commander Improved, WCINI.RPATH/MPATH and MD20 panel switch.
; This is a hint only. Never write to WC memory or the volume.
ThemeWC
    SETPAGE3 #f7
    ld a,(#dffc)
    ld hl,#d000
    cp #41
    jr z,.copy
    ld h,#e0
    cp #42
    jr nz,.unknown
.copy
    ld de,ThemePath
    ld bc,#ffc          ; stop before the active-panel byte
.byte
    ld a,(hl)
    ldi
    jp po,.unknown
    cp #ff
    jr nz,.byte
    jr .restore
.unknown
    xor a
    ld (ThemePath),a
.restore
    RESTPAGE3
    ld hl,ThemePath
    ld a,(hl)
    sub '1'             ; WC 1/2 = Z-Controller SD/SD2
    cp DK_DEVS_OK
    jr nc,.fail
    ld (Dk_Dev),a
    inc hl
    ld a,(hl)
    cp ':'
    jr nz,.fail
    inc hl
    ld a,(hl)
    cp #5c
    jr nz,.fail
    call ThemeRoot
    ret c
    ld hl,ThemePath+3
.part
    ld a,(hl)
    cp #ff
    jr z,.verify
    ld de,ThemePart+1
    ld b,DiskNameSize-1
.char
    ld a,(hl)
    inc hl
    cp #5c
    jr z,.dir
    cp 32
    jr c,.fail
    cp #ff
    jr z,.fail
    ld (de),a
    inc de
    djnz .char
.fail
    scf
    ret
.dir
    ld a,b
    cp DiskNameSize-1
    jr z,.fail
    xor a
    ld (de),a
    ld a,#10
    ld (ThemePart),a
    push hl
    ld hl,ThemePart
    call ThemeFind
    pop hl
    ret c
    push hl
    call Disk_Enter
    pop hl
    ret c
    jr .part
.verify
    ld hl,ThemeProgram
    call ThemeFind
    ret c
    ld a,d
    or e
    or h
    or l
    jr z,.fail
    ld hl,ThemeFile
    jp ThemeFind

ThemeStore
    ld hl,0 ; opaque T9 even for legacy themes
    ld (TextPalette+18),hl
    add a,high ThemeSlots
    ld d,a
    ld e,0
    ld hl,Tr_Colors
    ld bc,64
    ldir
    ld hl,TextPalette
    ld bc,32
    ldir
    ld hl,Spr_Pal_Data
    ld bc,32
    ldir
    ret
ThemeRestore
    add a,high ThemeSlots
    ld h,a
    ld l,0
    ld de,Tr_Colors
    ld bc,64
    ldir
    ld de,TextPalette
    ld bc,32
    ldir
    ld de,Spr_Pal_Data
    ld bc,32
    ldir
    ret

; Each section inherits the original built-in palette independently.
ThemeParse
    xor a
    ld (ThemeVDAC),a
    ld hl,ThemeNames+ThemeNameSize
    ld (ThemeNextName),hl
    ld hl,ThemeBuffer
    ld iy,ThemeEmpty
.line
    ld a,(hl)
    or a
    ret z
    cp '['
    jr z,.section
    cp 'V'
    jr z,.vdac
    cp 'T'
    jr nz,.next
    push hl
    ld de,ThemeKey
    ld b,6
    jr .match
.vdac
    push hl
    ld de,VDACKey
    ld b,6
.match
    ld a,(de)
    cp (hl)
    jr nz,.miss
    inc de
    inc hl
    djnz .match
    ld a,(de)
    or a
    jr z,.selected
    ld a,(hl)
    cp 33
    jr nc,.miss
    ld a,1
    ld (ThemeVDAC),a
    jr .miss
.selected
    push hl
    pop iy
.miss
    pop hl
.next
    ld a,(hl)
    or a
    ret z
    inc hl
    cp 10
    jr nz,.next
    jr .line
.section
    xor a
    ld (ThemeMatched),a
    ld a,(ThemeCount)
    cp ThemeMax
    ret nc
    inc hl
    ld de,(ThemeNextName)
    ld b,ThemeNameSize
.name
    ld a,(hl)
    cp ']'
    jr z,.endName
    cp 33
    jr c,.next
    ld (de),a
    inc de
    inc hl
    djnz .name
    jr .next
.endName
    ld a,b
    cp ThemeNameSize
    jr z,.next
    xor a
    ld (de),a
    push hl
    ld hl,(ThemeNextName)
    push iy
    pop de
.cmp
    ld a,(de)
    cp 33
    jr c,.end
    cp (hl)
    jr nz,.colors
    inc hl
    inc de
    jr .cmp
.end
    ld a,(hl)
    or a
    jr nz,.colors
    ld a,1
    ld (ThemeMatched),a
.colors
    xor a
    ld (ThemePWM),a
    call ThemeRestore
    pop hl
.scan
    ld a,(hl)
    or a
    jr z,.save
    inc hl
    cp 10
    jr nz,.scan
    ld a,(hl)
    cp '['
    jr z,.save
    push hl
    call ThemeColor
    pop hl
    jr .scan
.save
    ; Never partially apply a full-DAC palette on the stock display.
    ; Discard the whole section, reusing its name slot for the next one.
    ld a,(ThemePWM)
    or a
    jp nz,.line
    push hl
    ld hl,(ThemeNextName)
    ld de,ThemeNameSize
    add hl,de
    ld (ThemeNextName),hl
    ld a,(ThemeMatched)
    or a
    ld a,(ThemeCount)
    jr z,.store
    ld (ThemeCurrent),a
.store
    call ThemeStore
    ld hl,ThemeCount
    inc (hl)
    pop hl
    jp .line
ThemeNextName dw 0
ThemeEmpty db 0
ThemeKey db "Theme=",0
VDACKey db "VDAC=1",1
ThemeMatched db 0
ThemeVDAC db 0
ThemePWM db 0
ThemeColor
    ld a,(hl)
    ld de,TextPalette
    cp 'T'
    jr z,.key
    ld de,Spr_Pal_Data
    cp 'P'
    jr z,.key
    ld de,Tr_Colors
    cp 'B'
    jr z,.key
    ld de,Tr_Colors+32
    cp 'L'
    ret nz
.key
    inc hl
    call ThemeHex
    ret c
    add a,a
    add a,e
    ld e,a
    jr nc,.value
    inc d
.value
    inc hl
    ld a,(hl)
    cp '='
    ret nz
    push de
    ld de,0
    ld b,4
.digit
    inc hl
    call ThemeHex
    jr c,.bad
    dup 4
    sla e
    rl d
    edup
    or e
    ld e,a
    djnz .digit
    inc hl
    ld a,(hl)
    cp 33
    jr nc,.bad
    bit 7,d
    jr nz,.bad
    ld a,(ThemeVDAC)
    or a
    jr nz,.apply
    ld a,d
    and #1c
    jr nz,.pwm
    ld a,e
    and #e7
    jr z,.apply
.pwm
    ld (ThemePWM),a
    jr .bad
.apply
    pop hl
    ld (hl),e
    inc hl
    ld (hl),d
    ret
.bad
    pop de
    ret

ThemeHex
    ld a,(hl)
    sub '0'
    ret c
    cp 10
    jr c,.decimal
    and #df
    sub 17
    ret c
    cp 6
    jr nc,.bad
    add a,10
.decimal
    or a
    ret
.bad
    scf
    ret

    assert $ <= ThemeSlots
