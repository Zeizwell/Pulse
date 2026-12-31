; One pass through the cached MOD before playback. No GS I/O.
ModDuration
    ld hl,ModState
    ld de,ModState+1
    ld bc,ModStateEnd-ModState-1
    ld (hl),0
    ldir
    ld a,(ClassicPage)
    or a
    ret z
    ld a,6
    ld (ModSpeed),a
    ld hl,6*256
    ld (ModStep),hl
    ld a,125
    ld (ModBpm),a
    SETPAGE2 ClassicBase
.order
    ld a,(ModOrder)
    ld hl,#8000+950
    cp (hl)
    jp nc,.done
    cp 128
    jp nc,.done
    ld e,a
    ld d,0
    inc hl
    inc hl
    add hl,de
    ld a,(ClassicLimit)
    cp (hl)
    jp c,.bad
    jp z,.bad
    ld a,(hl)
    ld e,a
    and 15
    add a,a
    add a,a
    add a,high (#8000+1084)
    ld h,a
    ld l,low 1084
    ld (ModBase),hl
    ld a,e
    dup 4
    rrca
    edup
    and 7
    add a,ClassicBase
    SWAPPAGE 2,a
    inc a
    SETPAGE3 a
    ld hl,ModLoops
    ld de,ModLoops+1
    ld bc,7
    ld (hl),0
    ldir
.row
    ld hl,(ModBudget)
    dec hl
    ld (ModBudget),hl
    ld a,h
    or l
    jp z,.abort
    ld a,(ModRow)
    ld l,a
    ld h,0
    dup 4
    add hl,hl
    edup
    ld de,(ModBase)
    add hl,de
    ld de,2
    add hl,de
    ld a,255
    ld (ModJump),a
    ld (ModLoopTo),a
    xor a
    ld (ModBreak),a
    inc a
    ld (ModRepeat),a
    ld b,4
.channel
    ld a,(hl)
    and 15
    inc hl
    ld c,(hl)
    inc hl
    inc hl
    inc hl
    cp 11
    jr c,.skip
    push bc
    push hl
    call ModEffect
    pop hl
    pop bc
.skip
    djnz .channel
    ld a,(ModRepeat)
    ld b,a
    ld de,(ModStep)
    ld hl,(ModState)
.add
    add hl,de
    jr nc,.more
    push hl
    ld hl,(ModFrames+1)
    inc hl
    ld (ModFrames+1),hl
    pop hl
.more
    djnz .add
    ld (ModState),hl
    ld a,(ModJump)
    cp 255
    jr nz,.jump
    ld a,(ModLoopTo)
    cp 255
    jr nz,.again
    ld a,(ModRow)
    inc a
    cp 64
    jr z,.next
.again
    ld (ModRow),a
    jp .row
.next
    ld a,(ModOrder)
    inc a
.jump
    ld hl,ModOrder
    cp (hl)
    jr c,.end
    jr z,.end
    ld (hl),a
    ld a,(ModBreak)
    ld (ModRow),a
    RESTPAGE3
    SWAPPAGE 2,ClassicBase
    jp .order
.abort
    RESTPAGE3
.bad
    xor a
    ld (ModFrames),a
    ld (ModFrames+1),a
    ld (ModFrames+2),a
    jr .done
.end
    RESTPAGE3
.done
    RESTPAGE2
    ret

ModEffect
    cp 15
    jr z,.tempo
    cp 14
    jr z,.extended
    cp 11
    jr nz,.break
    ld a,c
    cp 128
    jr c,.target
    xor a
.target
    ld (ModJump),a
    xor a
    ld (ModBreak),a
    ret
.break
    cp 13
    ret nz
    ld a,(ModJump)
    cp 255
    jr nz,.digit
    ld a,(ModOrder)
    inc a
    ld (ModJump),a
.digit
    ld a,c
    and 240
    rrca
    rrca
    ld d,a
    rrca
    add a,d
    add a,d
    ld d,a
    ld a,c
    and 15
    add a,d
    cp 64
    jr c,.save
    xor a
.save
    ld (ModBreak),a
    ret
.extended
    ld a,c
    and 15
    ld e,a
    xor c
    cp #e0
    jr nz,.loop
    ld a,e
    inc a
    ld (ModRepeat),a
    ret
.loop
    cp #60
    ret nz
    ld hl,ModLoops-2
    ld d,0
    ld a,e
    ld e,b
    add hl,de
    add hl,de
    or a
    jr nz,.count
    ld a,(ModRow)
    ld (hl),a
    ret
.count
    inc hl
    ld d,a
    ld a,(hl)
    or a
    jr nz,.dec
    ld (hl),d
    jr .loopBack
.dec
    dec (hl)
    ret z
.loopBack
    dec hl
    ld a,(hl)
    ld (ModLoopTo),a
    ret
.tempo
    ld a,c
    or a
    jr nz,.set
    ld (ModJump),a
    ret
.set
    ld hl,ModSpeed
    cp 32
    jr c,.update
    ld hl,ModBpm
.update
    cp (hl)
    ret z
    ld (hl),a
    ; 8.8 frames per row = speed * 125 / BPM, rounded.
    ld a,(ModSpeed)
    ld b,a
    ld hl,0
    ld de,125
.mul
    add hl,de
    djnz .mul
    ld a,(ModBpm)
    ld e,a
    ld bc,0
.div
    or a
    sbc hl,de
    jr c,.frac
    inc c
    jr .div
.frac
    add hl,de
    ld a,8
.bit
    add hl,hl
    or a
    sbc hl,de
    jr nc,.one
    add hl,de
    or a
    jr .shift
.one
    scf
.shift
    rl c
    rl b
    dec a
    jr nz,.bit
    add hl,hl
    sbc hl,de
    jr c,.store
    inc bc
.store
    ld (ModStep),bc
    ret

ModState db 0
ModFrames defs 3
ModOrder db 0
ModRow db 0
ModBudget dw 0
ModStateEnd
ModSpeed db 0
ModBpm db 0
ModStep dw 0
ModBase dw 0
ModJump db 0
ModBreak db 0
ModRepeat db 0
ModLoops defs 8
ModLoopTo db 0
