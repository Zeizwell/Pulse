    org #8000
    
Start:
    di
    
    ld      sp,#7FFF
    ; Вторую страницу заполнит Scr_Copy, второй шрифт подготовит Font2_Init.
    ld bc,PAGE3
    ld a,PAGE_TEXT
    out (c),a
    call ClearBootText
    call    Init_Video_90x36

        

     ;------- Очистка SAT области спрайтов
    ld bc, FMADDR           ; Наш порт $15AF
    ld a, #10               ; Открываем SAT спрайтов на запись в окне #0000..#01FF
    out (c), a              ; ПЛИС перехватывает сигналы /WR
    push bc
    xor a
    LD HL,#0200
    ld b,2
  
.ll3
    ld (hl),a
    inc l
    jr nz, .ll3
    inc h
    djnz .ll3
    ; S0 / T0 / S1 / T1 / S2. Two inactive LEAP descriptors put
    ; the cursor alone in S2. Slot order by itself cannot override T1.
    ld a,#40
    ld (FM_SFILE+(MOUSE_SFILE_SLOT-2)*6+1),a
    ld (FM_SFILE+(MOUSE_SFILE_SLOT-1)*6+1),a
    xor a
    pop bc
    out (c),a
;-----------------------------------------------

    ; Переключение окна #0000..#3FFF на ОЗУ и разрешение записи в него
    ld bc, MEMCONFIG        ; Системный регистр $21AF
    ld a, MEM_W0RAM | MEM_W0WE | MEM_W0MAP_N ; Маска $08 | $02 = $0A
    out (c), a              ; Физическое отключение ПЗУ в Слоте 0
    
    ld bc, PAGE0
    ld a,PAGE_CORE0
    out (c),a               ; коре в окне 0 - теперь доступна CUR_PAGES

    ; заполняем тени страниц (окно 2 - мы тут исполняемся, страница та же)
    MAPPAGE 0,PAGE_CORE0
    MAPPAGE 1,PAGE_CORE1
    MAPPAGE 2,PAGE_CORE2
    MAPPAGE 3,PAGE_CORE3

    ld sp,STACK_TOP         ; стек в коре, до этого жили на #7FFF

    ld bc, INTMASK
    ld a, %00000001         ; Бит 0 = 1 (Разрешить Frame INT от видеоконтроллера)
    out (c), a

;-----------------------------------------------

    
    jp      Core_Start

ClearBootText
    ld hl,#c000
    ld de,#c001
    ld bc,36*256-1
    ld (hl),0
    ldir
    ret
