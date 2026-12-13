    MACRO MAPPAGE win,page
        ld b,page
        ld a,b
        ld (SV_PAGES+win),a     ; сначала тень, потом порт
        ld bc,PAGE0+win*#100
        out (c),a
    ENDM

    MACRO SETPAGE0 page
        SETPAGE 0,page
    ENDM
    MACRO SETPAGE1 page
        SETPAGE 1,page
    ENDM
    MACRO RESTPAGE0
        RESTPAGE 0
    ENDM
    MACRO RESTPAGE1
        RESTPAGE 1
    ENDM
