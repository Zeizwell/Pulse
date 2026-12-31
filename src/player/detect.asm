Backend_Detect
    xor a
    ld (GS_RomText),a
    ld hl,Cards
    ld de,Cards+1
    ld bc,CardsEnd-Cards-1
    ld (hl),a
    ldir
    ; На повторном опросе не оставлять память ранее найденной карты.
    ld hl,GS_MemFlags
    ld de,GS_MemFlags+1
    ld bc,GS_MemEnd-GS_MemFlags-1
    ld (hl),a
    ldir
    call ProbeAY
    xor a
    ld (GSLastCmd),a
    ld (GSLogN),a
    ; Let a busy GS finish its previous command before the first #23.
    ; Never overwrite a pending command when the wait expires.
    ld bc,0
.ready
    in a,(#bb)
    ld (GSLogBB),a
    rrca
    jr nc,.probe
    dec bc
    ld a,b
    or c
    jr nz,.ready
    ld hl,"BS"
    call GSLogFault
    or a
    ret
.probe
    xor a
    ld (GSDeferred),a           ; explicit probe resets flags with #00
    ; Z-Player 5.1, zplayer51_gs.bin events 20478..20486.
    ; #00 clears the interface flags without resetting the GS CPU.
    ; Cold GS may still be testing RAM. Wait for this command only once.
    ld d,40
    xor a
    call GS_LongCommand
    ccf
    ret nc
    call ProbeFlags
    ret nc
    call ProbeFlags
    ret nc
    call ProbePages
    ret nc
    ld (GS_LastPage),a
    call ProbeMemory
    ld hl,Caps
    set 0,(hl)
    ld a,GS_CLASSIC
    ld (GS_Kind),a
    call GS_Ready
    ret c
    call Gsc_Detect
    jp nc,ProbeRomVersion
    cp 1
    jr nz,.close
    ld de,Reply
    call Gsc_Version
    jr nc,.close
    ld hl,Reply
    ld de,GS_Ver
    ld bc,3
    ldir
    ld a,(GS_Ver)
    cp 1
    jr nz,.close
    ld a,GS_TRINITY
    ld (GS_Kind),a
    ld hl,Caps
    set 1,(hl)
    ld hl,ProbePacket
    ld de,Reply
    call Gsc_Files
    call ProbeOK
    jr nz,.music
    ld hl,Caps
    set 2,(hl)
.music
    ld hl,ProbePacket
    ld de,Reply
    call Gsc_Player
    call ProbeOK
    jr nz,.close
    ld hl,Caps
    set 3,(hl)
.close
    jp Gsc_Close
ProbeFlags
    xor a
    out (#b3),a
    in a,(#bb)
    ld (GSLogBB),a
    rlca
    jr nc,.flags
    xor a
    call GS_Command
    jr c,.fail
    in a,(#bb)
    ld (GSLogBB),a
    rlca
    ccf
    ret c
.flags
    ld hl,"FL"
    call GSLogFault
.fail
    or a
    ret
; #23 is read-only. Extend WC once without resending the command.
; Carry set only when the page index was received.
ProbePages
    ld a,#23
    ld d,2
    call GS_LongCommand
    jr GS_First.result
; Classic GS: SC, WC, GD. Only subsequent bytes require WN.
GS_First
    call GS_Send
    jr c,.fail
    ld bc,0
    call GS_Command.wait
    jr nc,.read
    ld a,(GSLastCmd)
    cp #20
    jr z,.three
    cp #21
    jr z,.three
    cp #63
    jr z,.four
    cp #64
    ld a,#41
    jr nz,.late
.four
    ld a,#44
    jr .late
.three
    ld a,#43
.late
    ld (GSDeferred),a
    jr .fail
.result
    jr c,.fail
.read
    jp GSLogRead
.fail
    or a
    ret
; Standard GS ROM banner at #0138. Read "1.05a" via PEEK #17.
; #1D/#8B is shared by GS and NeoGS and cannot identify hardware.
; Publish only after validating the full reply, including optional suffix.
ProbeRomVersion
    ld hl,#0138
    ld de,GS_RomText
.read
    call GS_Ready
    jr c,.invalid
    ld a,l
    out (#b3),a
    ld a,#17
    call GS_Command
    jr c,.invalid
    ld a,h
    out (#b3),a
    call GSLogNext
    jr nc,.invalid
    ld (de),a
    inc de
    inc l
    ld a,l
    cp #3d
    jr nz,.read
    xor a
    ld (de),a
    ld hl,GS_RomText
    call .digit
    jr nc,.invalid
    ld a,(hl)
    cp "."
    jr nz,.invalid
    inc hl
    call .digit
    jr nc,.invalid
    call .digit
    jr nc,.invalid
    ld a,(hl)
    or a
    ret z
    cp " "
    jr z,.trim
    sub "a"
    cp 26
    ret c
.invalid
    ld hl,GS_RomText
.trim
    ld (hl),0
    ret
.digit
    ld a,(hl)
    inc hl
    sub "0"
    cp 10
    ret

; #23 у разных реализаций трактуется по-разному. Для объёма читать
; собственные ответы #20 и #21. Не сбрасывать GS, не загружать код в неё.
; Обрыв многобайтного ответа не должен превращаться в правдоподобное число.
ProbeMemory
    ld a,#20
    call GS_ReadBytes
    ret nc
    ld b,a
    or d
    or e
    ret z
    ld (GS_Total),de
    ld a,b
    ld (GS_Total+2),a
    ld a,1
    ld (GS_MemFlags),a
    ld a,#21
    call GS_ReadBytes
    ret nc
    ld b,a
    ld hl,(GS_Total)
    or a
    sbc hl,de
    ld a,(GS_Total+2)
    sbc a,b
    ret c                   ; свободно больше общего объёма
    ld (GS_Free),de
    ld a,b
    ld (GS_Free+2),a
    ld a,3
    ld (GS_MemFlags),a
    ret

; A=#20 или #21 -> CF=1, A:DE число байтов. При тайм-ауте CF=0.
; Каждый следующий байт поступает после чтения предыдущего через #B3.
GS_ReadBytes
    call GS_First
    ret nc
    ld e,a
    call GSLogNext
    jr nc,.two
    ld d,a
    call GSLogNext
    ret c
    ld a,1
    jr .late
.two
    ld a,2
.late
    ld (GSDeferred),a
    ret
ProbeOK
    jr nc,.no
    ld a,l
    cp 2
    ret nz
    ld hl,(Reply)
    ld de,#100
    or a
    sbc hl,de
    ret
.no ld a,1
    or a
    ret

; Проверяем независимость R0 на #FF и #FE. Возвращаем оба байта.
ProbeAY
    xor a
    ld (ScopePhase),a
    ld (ScopeValid),a
    ld (AY_FX_Mask),a
    ld (AY_FX_Ver),a
    ld (AY_FX_Ver+1),a
    ld a,#ff
    call SelectR0
    in d,(c)
    ld a,#fe
    call SelectR0
    in e,(c)
    ld a,#ff
    call SelectR0
    ; Probe both sockets even when #FF is missing. Do not touch R13.
    ; Last FF read distinguishes independent registers from one shared R0.
    ld a,#55
    call ProbeWriteRead
    ld (AYReadback),a
    ld a,#aa
    call ProbeWriteRead
    ld (AYReadback+1),a
    ld a,#fe
    call SelectR0
    ld a,#aa
    call ProbeWriteRead
    ld (AYReadback+2),a
    ld a,#55
    call ProbeWriteRead
    ld (AYReadback+3),a
    ld a,#ff
    call SelectR0
    call ProbeRead
    ld (AYReadback+4),a
    ld hl,Caps
    ld a,(AYReadback)
    cp #55
    jr nz,.restore
    ld a,(AYReadback+1)
    cp #aa
    jr nz,.restore
    set 4,(hl)
    ld a,(AYReadback+2)
    cp #aa
    jr nz,.restore
    ld a,(AYReadback+3)
    cp #55
    jr nz,.restore
    ld a,(AYReadback+4)
    cp #aa
    jr nz,.restore
    set 5,(hl)
.restore
    ld a,#fe
    call SelectR0
    ld a,e
    call WriteSelected
    ld a,#ff
    call SelectR0
    ld a,d
    call WriteSelected
    ld a,(Caps)
    and CAP_AY
    ret z
    ; #FF и #FE могут обслуживаться разными платами.
    ld a,#ff
    call ProbePSG
    ld (AY_Profile),a
    ld a,(Caps)
    and CAP_TS
    jr z,.done
    ld a,#fe
    call ProbePSG
    rlca
    rlca
    rlca
    rlca
    ld hl,AY_Profile
    or (hl)
    ld (hl),a
.done
    ld a,#ff
    jp SelectR0

; A=#FF или #FE -> A=PSG_*. Вызывать только до запуска воспроизведения.
; Сохранить R0, R1. При неполной дешифрации #C0 и #C1 попадают в них.
; На выходе восстановить оба регистра даже при тайм-ауте ответа Trinity.
ProbePSG
    ld d,a
    call SelectR0
    in e,(c)
    push de
    ld a,1
    out (c),a
    in a,(c)
    push af
    ld a,(Caps)
    and CAP_TS
    jr z,.service
    ; Оставить в R0 значение, невозможное в статусе YM2203.
    ld a,d
    call SelectR0
    ld a,#aa
    call WriteSelected
    ld a,d
    and #fd                 ; #FD / #FC, статус вместо данных
    call SelectR0
    in a,(c)
    ld h,a
    ld a,d
    call SelectR0
    in a,(c)
    cp #aa
    jp nz,.unknown
    ; Биты 0,1 — таймеры, 7 — BUSY. Unreal CHRV отвечает #7F.
    ; Отсекаем открытую шину #FF. Не пишем в регистры таймеров и FM.
    ld a,h
    cp #7f
    jr z,.fm
    and #7c
    jr nz,.service
.fm ld a,PSG_2203
    jp .restore
.service
    ld e,0                  ; максимум 256 опросов, как в FT2
    call SelectFXChip
    push de
    call Ayfx_InfoSend
    pop de
.wait
    call SelectFXChip
    push de
    call Ayfx_SvcState
    pop de
    cp AYFX_SVC_REPLY
    jr z,.info
    cp AYFX_SVC_BUSY
    jr nz,.ordinary
    dec e
    jr nz,.wait
    jr .ordinary
.info
    call SelectFXChip
    push de
    ld hl,Reply
    call Ayfx_Info
    pop de
    ld hl,Reply
    ld bc,Ayfx_Sign
    ld e,4
.sign
    ld a,(bc)
    cp (hl)
    jr nz,.ordinary
    inc hl
    inc bc
    dec e
    jr nz,.sign
    ld a,(hl)               ; пятый байт — версия протокола
    or a
    jr z,.ordinary
    cp #ff
    jr z,.ordinary
    ld hl,AY_FX_Mask
    bit 0,d
    jr z,.fx2
    ld (AY_FX_Ver),a
    set 0,(hl)
    jr .fx
.fx2
    ld (AY_FX_Ver+1),a
    set 1,(hl)
.fx ld hl,Caps
    set 6,(hl)
    ld a,PSG_TRINITY
    jr .restore
.ordinary
    ; Старшие биты R1 не участвуют в периоде. Проверяем две маски,
    ; клоны и эмуляторы могут отличаться от маркировки корпуса.
    ld a,d
    call SelectR0
    ld a,1
    out (c),a
    ld a,#a5
    call WriteSelected
    in h,(c)
    ld a,#5a
    call WriteSelected
    in l,(c)
    ld a,h
    cp #05
    jr nz,.ym
    ld a,l
    cp #0a
    jp nz,.unknown
    ld a,PSG_8910
    jr .restore
.ym cp #a5
    jp nz,.unknown
    ld a,l
    cp #5a
    jp nz,.unknown
    ld a,PSG_2149
    jr .restore
.unknown
    xor a
.restore
    ld h,a
    pop af
    ld l,a
    pop de
    ld a,d
    call SelectR0
    ld a,e
    call WriteSelected
    ld a,1
    out (c),a
    ld a,l
    call WriteSelected
    ld a,h
    ret
SelectFXChip
    ld bc,#fffd
    out (c),d
    ret
; A=команда выбора. BC=#FFFD, выбран R0.
ProbeWriteRead
    call WriteSelected
ProbeRead
    ; Startup only. Give physical YM chips time before the readback.
    push bc
    ld b,32
.wait
    djnz .wait
    pop bc
    in a,(c)
    ret
SelectR0
    ld bc,#fffd
    out (c),a
    xor a
    out (c),a
    ret
WriteSelected
    ld b,#bf
    out (c),a
    ld b,#ff
    ret
