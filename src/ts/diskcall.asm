; Resident FAT32 call gate. No stack switch, DI/EI, IM changes or window 0 writes.
; Arguments and results AF/BC/DE/HL are the native FAT32 ABI. IX/IY preserved.
; Shadow registers are scratch. The frame ISR saves both sets and all mappings.
; Never call FAT32 recursively from an interrupt.
    macro DISK_ENTRY target
        push ix
        ld ix,target
        jp DiskInvoke
    endm
; DISK_ENTRY завершает обёртку через JP. RET вернётся прямо к вызывающему коду.
; Окна 1 и 2 временно заняты PAGE_FAT_CODE и PAGE_FAT_WORK. Передавай указатели
; только в окна 0 и 3. Стек и IM1 остаются в окне 0, окно 3 выбирает приложение.
; EXX и обмен AF защищают аргументы и результат от макросов смены страниц.
; DiskCode хранит сырой A до обработки обёрткой. Это не всегда код ошибки.
DiskInvoke
    push iy
    ex af,af'
    exx
    SETPAGE1 PAGE_FAT_CODE
    SETPAGE2 PAGE_FAT_WORK
    exx
    ex af,af'
    call .run
    ld (DiskCode),a
    ex af,af'
    exx
    RESTPAGE2
    RESTPAGE1
    exx
    ex af,af'
    pop iy
    pop ix
    ret
.run
    jp (ix)

    include "src/ts/disk.asm"
