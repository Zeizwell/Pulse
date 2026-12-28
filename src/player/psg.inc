 ; PSG commands are read directly from pages #22..#3f in window 3.
PSGMagic db "PSG",#1a
PSGBank db 0
PSGLast db 0
PSGEnd dw 0
PSGPtr dw 0
PSGWait dw 0
PSGCmd db 0
PSGCheck
    ld hl,#8000
    ld de,PSGMagic
    ld b,4
    call CompareBytes
    jp nz,Invalid
    ld a,(#8005)
    or a
    jr z,.ok
    cp 50
    jp nz,Invalid
.ok
    ld a,1
    ld b,0
    jp Pulse_RequireAY

PSGStart
    ld a,PAGE_MUSIC
    ld (PSGBank),a
    SWAPPAGE 3,a
    ld hl,#c010
    ret

; Carry marks EOF. Move to the next bank only when another byte is needed.
PSGNext
    ld a,h
    or a
    jr nz,.check
    ld h,#c0
    ld a,(PSGBank)
    inc a
    ld (PSGBank),a
    SWAPPAGE 3,a
.check
    ld a,(PSGLast)
    ld b,a
    ld a,(PSGBank)
    cp b
    jr nz,.byte
    ld bc,(PSGEnd)
    ld a,h
    cp b
    jr nz,.byte
    ld a,l
    cp c
    scf
    ret z
.byte
    ld a,(hl)
    inc hl
    or a
    ret

PSGInit
    ld hl,(Length32)
    ld a,(Length32+2)
    sla h
    rla
    sla h
    rla
    add a,PAGE_MUSIC
    ld (PSGLast),a
    ld hl,(Length32)
    set 7,h
    set 6,h
    ld (PSGEnd),hl
    call PSGStart
    ld de,0
    ld ix,0
.scan
    call PSGNext
    jr c,.done
    cp #fd
    jr z,.done
    jr c,.pair
    ld ix,0
    cp #ff
    jr z,.one
    call PSGNext
    jp c,Bad
    or a
    jp z,Bad
    push hl
    ld l,a
    ld h,0
    add hl,hl
    add hl,hl
    add hl,de
    ex de,hl
    pop hl
    jp c,Describe.tooLarge
    jr .check
.one
    inc de
    ld a,d
    or e
    jp z,Describe.tooLarge
.check
    ld a,d
    cp #ff
    jr nz,.scan
    ld a,e
    or a
    jp nz,Describe.tooLarge
    jr .scan
.pair
    cp 16
    jp nc,Bad
    ; Bound interrupt time even for malformed dumps.
    inc ix
    ld a,ixl
    cp 33
    jp nc,Bad
    ld a,d
    or e
    jr nz,.value
    inc de
.value
    call PSGNext
    jp c,Bad
    jr .scan
.done
    ld a,d
    or e
    jp z,Bad
    ld hl,0
    ld (LoopFrame),hl
    ld hl,LoopFrame
    ld (Title),hl
    ld (Author),hl
    ld a,50
    ld (Rate),a
    call SetFrames
    jp Ready

PSGReset
    call PSGStart
    call PSGNext
    ld (PSGCmd),a
    ld (PSGPtr),hl
    ld hl,0
    ld (PSGWait),hl
    xor a
    ld (Phase),a
    ret

PSGTick
    ld hl,(PSGWait)
    ld a,h
    or l
    jr z,.begin
    dec hl
    ld (PSGWait),hl
    ld a,h
    or l
    jp nz,TickRows
    call .map
    jr .next
.begin
    call .map
    ld a,(PSGCmd)
    cp #ff
    jr z,.next
    cp #fe
    jr nz,.pair
    call PSGNext
    ld (PSGPtr),hl
    ld l,a
    ld h,0
    add hl,hl
    add hl,hl
    dec hl
    ld (PSGWait),hl
    jp TickRows
.next
    call PSGNext
    jp c,TickRows
    cp #fd
    jr nc,.save
.pair
    ld e,a
    ld d,0
    call PSGNext
    ld d,a
    ld a,e
    cp 14
    jr nc,.next
    ld bc,#fffd
    out (c),a
    ld b,#bf
    out (c),d
    cp 13
    ld a,d
    jr nz,.store
    ld (AyShapes),a
.store
    push hl
    ld d,0
    ld hl,AyRegs
    add hl,de
    ld (hl),a
    pop hl
    jr .next
.save
    ld (PSGCmd),a
    ld (PSGPtr),hl
    jp TickRows
.map
    ld a,(PSGBank)
    SWAPPAGE 3,a
    ld hl,(PSGPtr)
    ret
