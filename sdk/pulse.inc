; Публичные входы ядра. Вызывать из основного цикла, не из IM1.
; AF, BC, DE, HL, IX, IY могут меняться. Если не указано иное, A=0 успех, иначе ошибка.
PULSE_VERSION equ 1
PULSE_API     equ #3800
Pulse_Check   equ PULSE_API       ; A состояние, B формат, C возможности
Pulse_Play    equ PULSE_API+3     ; запуск загруженного с начала
Pulse_Stop    equ PULSE_API+6
Pulse_Pause   equ PULSE_API+9
Pulse_Resume  equ PULSE_API+12
Pulse_Load    equ PULSE_API+15    ; A индекс файла в каталоге
Pulse_Mount   equ PULSE_API+18    ; A номер SD (0/1), корень
Pulse_Enter   equ PULSE_API+21    ; A индекс папки
Pulse_Entry   equ PULSE_API+24    ; A индекс -> HL запись в ядре [флаг, имя, 0], CF если нет
Pulse_Count   equ PULSE_API+27    ; A число записей
Pulse_Key     equ PULSE_API+30    ; Z пусто, иначе A код, C модификаторы
Pulse_Mouse   equ PULSE_API+33    ; A кнопка, HL 4 байта снимка -> A события
Pulse_Version equ PULSE_API+36
PS_EMPTY      equ 0
PS_READY      equ 1
PS_PLAYING    equ 2
PS_PAUSED     equ 3
FMT_NONE      equ 0
FMT_PT3       equ 1
FMT_MOD       equ 2
FMT_XM        equ 3
FMT_S3M       equ 4
CAP_GS        equ 1
CAP_TRIN_GS   equ 2
ERR_STATE     equ 1
ERR_DISK      equ 2
ERR_FORMAT    equ 3
ERR_SIZE      equ 4
ERR_DEVICE    equ 5
ERR_TIMEOUT   equ 6
ERR_BUSY      equ 7
ERR_FULL      equ 8
Pulse_Position equ PULSE_API+42 ; A=0, B=позиция, C=строка, D=скорость, E=BPM (Trinity GS)
Pulse_Type equ PULSE_API+39 ; A индекс -> A формат или 0
