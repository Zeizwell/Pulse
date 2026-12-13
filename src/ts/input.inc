SYS_VARS        equ #3D00
SV_PAGES        equ SYS_VARS+#01    ; 4  текущие страницы окон 0..3 (тени)
SV_MOUSE_COL    equ SYS_VARS+#11    ; 1  мышь: колонка знакоместа 0..89 (обновляется каждый кадр)
SV_MOUSE_ROW    equ SYS_VARS+#12    ; 1  мышь: строка знакоместа 0..35
SV_MOUSE_BUT    equ SYS_VARS+#13    ; 1  мышь: кнопки, 0 - нажата: бит 0 левая, 1 правая, 2 средняя
                                    ; Пиксели - только для спрайта стрелки, работать - в знакоместах.
; #14..#15 оставлены свободными для совместимости с раскладкой FT2.
; --- ввод (ведёт IM1; читать - через Key_Get / Mouse_Btn, см. srs/input.asm)
SV_FRAMES       equ SYS_VARS+#16    ; 2  счётчик кадров (+1 в каждом IM1)
SV_KB_DELAY     equ SYS_VARS+#18    ; 1  автоповтор клавиш: задержка, кадров
SV_KB_RATE      equ SYS_VARS+#19    ; 1  автоповтор клавиш: период, кадров
SV_MS_DELAY     equ SYS_VARS+#1A    ; 1  автоповтор кнопок мыши: задержка
SV_MS_RATE      equ SYS_VARS+#1B    ; 1  автоповтор кнопок мыши: период
SV_MS_DBL       equ SYS_VARS+#1C    ; 1  двойной клик: не дольше, кадров
SV_KEY_MODS     equ SYS_VARS+#1D    ; 1  модификаторы сейчас: KM_*
SV_KEY_HEAD     equ SYS_VARS+#1E    ; 1  очередь клавиш: куда пишет IM1 (0..15)
SV_KEY_TAIL     equ SYS_VARS+#1F    ; 1  очередь клавиш: откуда читают (0..15)
SV_MS_COUNT     equ SYS_VARS+#20    ; 12 события кнопок мыши - СЧЁТЧИКИ (IM1 только
                                    ;    увеличивает): по 4 байта на кнопку (левая,
                                    ;    правая, средняя): нажатий, отпусканий,
                                    ;    повторов, двойных
SV_KEY_DOWN     equ SYS_VARS+#40    ; 32 карта нажатых: бит = код PS/2 (E0-коды +128)
SV_KEY_Q        equ SYS_VARS+#60    ; 32 очередь клавиш: 16 x [код] [флаги KM_* | KF_REPEAT]

KM_SHIFT        equ %00000001       ; модификаторы
KM_CTRL         equ %00000010
KM_ALT          equ %00000100
KF_REPEAT       equ %10000000       ; в событии: автоповтор (иначе - нажатие)

; --- Коды клавиш (PS/2 набор 2, E0-коды +#80) - одни на всех
KEY_UP          equ #75+#80
KEY_DOWN        equ #72+#80
KEY_LEFT        equ #6B+#80
KEY_RIGHT       equ #74+#80
KEY_PGUP        equ #7D+#80
KEY_PGDN        equ #7A+#80
KEY_HOME        equ #6C+#80
KEY_END         equ #69+#80
KEY_ENTER       equ #5A
KEY_BACK        equ #66
KEY_TAB         equ #0D
KEY_ESC         equ #76
KEY_SPACE       equ #29
KEY_MINUS       equ #4E             ; '-'
KEY_PLUS        equ #55             ; '=' (+ без Shift)
KEY_KP_MINUS    equ #7B
KEY_KP_PLUS     equ #79
KEY_F5          equ #03
KEY_F6          equ #0B
KEY_F7          equ #7F             ; F7 (#83) коре сводит в #7F
KEY_F8          equ #0A
KEY_E           equ #24
KEY_T           equ #2C
KEY_A           equ #1C             ; паттерн: off (как VT)
KEY_K           equ #42             ;   стереть ноту
KEY_DEL         equ #71+#80         ; Delete
KEY_INS         equ #70+#80         ; Insert
KEY_I           equ #43
KEY_Y           equ #35
KEY_N           equ #31
KEY_Z           equ #1A
MB_LEFT         equ 0               ; номер кнопки мыши (смещение в SV_MS_COUNT / 4)
MB_RIGHT        equ 1
MB_MIDDLE       equ 2
ME_PRESS        equ 0               ; смещение счётчика события у кнопки
ME_RELEASE      equ 1
ME_REPEAT       equ 2
ME_DOUBLE       equ 3
    MACRO SETPAGE win,page
        ld b,page
        ld a,(SV_PAGES+win)
        push af
        ld a,b
        ld (SV_PAGES+win),a
        ld bc,#10AF+win*#100
        out (c),a
    ENDM

    MACRO RESTPAGE win
        pop af
        ld (SV_PAGES+win),a
        ld bc,#10AF+win*#100
        out (c),a
    ENDM

    MACRO SETPAGE2 page
        SETPAGE 2,page
    ENDM
; Сменить страницу окна, НЕ трогая стек: только внутри уже открытой пары SETPAGE..RESTPAGE
; этого окна (RESTPAGE вернёт ту, что была до SETPAGE). Портит A, BC
    MACRO SWAPPAGE win,page
        ld a,page
        ld (SV_PAGES+win),a
        ld bc,#10AF+win*#100
        out (c),a
    ENDM
    MACRO SWAPPAGE2 page
        SWAPPAGE 2,page
    ENDM
    MACRO SETPAGE3 page
        SETPAGE 3,page
    ENDM
    MACRO RESTPAGE2
        RESTPAGE 2
    ENDM
    MACRO RESTPAGE3
        RESTPAGE 3
    ENDM
