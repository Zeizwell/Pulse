; Pulse SD API. Names live in the core, sector buffers in window 3.
; Select 0 (SD) or 1 (SD2) before mounting. Z = success, NZ = error A.
; Правило Z=успех выше относится только к монтированию. Остальные флаги см. у входов.
; Один контекст на весь плеер. IX/IY сохраняются. Все прочие регистры, включая
; теневые, считать испорченными, кроме заявленных результатов. Вызов из IM1 запрещён.
; Порядок: Disk_Mount, Disk_Root, Disk_Find, затем Disk_Enter либо Disk_Read.
DK_DEVS_OK equ 2
Dk_Dev db 0
; Вход: Dk_Dev=0 для SD1 или 1 для SD2. IDE здесь нет. Повторить при смене карты.
; Выход: Z, A=0 — том готов. NZ — ошибка в A. Стадия 1 — порт, 2 — поиск тома.
Disk_Mount
    ld hl,FAT32_PORT_TABLE
    ; BIND latches the unit. DEVICE_INIT ignores its input A.
    ld a,1
    ld (DiskStage),a
    ld a,(Dk_Dev)
    call DiskBind
    ret nz
    call DiskInit
    ret nz
    ld a,2
    ld (DiskStage),a
    DISK_ENTRY FAT32_MOUNT
; Внутренний вход. HL -> таблица init/read/write/sync, A=номер. Сбрасывает том.
DiskBind
    DISK_ENTRY FAT32_BIND
; Внутренний вход. Устройство уже выбрано в BIND. Z — успех, NZ — ошибка в A.
DiskInit
    DISK_ENTRY FAT32_DEVICE_INIT

; Root / enter the directory found by Disk_Find. Carry = failure.
; Без аргументов. Сбросить выбор файла и итератор, перейти в корень. CF=1 — ошибка в A.
Disk_Root
    ld a,3
    ld (DiskStage),a
    DISK_ENTRY FAT32_SET_ROOT
; Без аргументов. Войти в каталог после Disk_Find. CF=1 — ошибка в A.
; При успехе итератор начинается заново, предыдущий выбор сброшен.
Disk_Enter
    ld a,3
    ld (DiskStage),a
    DISK_ENTRY FAT32_SET_DIR
; DE = entry buffer. Carry = error, Z = end, A = 1 for an entry.
; Перед каждым вызовом DE=DirTemp в окне 3. Проверять CF, затем Z, затем A=1.
; +12 тип (0 каталог, #10 файл), +13 имя до 255 байтов и ноль. Скопировать до
; переиспользования буфера. Итератор хранится в драйвере. Пример: src/core/catalog.asm.
Disk_Next
    DISK_ENTRY FAT32_NEXT_ENTRY
; HL = [type, terminated name]. Carry also reports missing files.
; HL -> [тип, имя, 0], тип 0 файл, #10 каталог. Для записи Disk_Next инвертировать
; бит 4 в копии типа один раз. Это уже делает FindEntry в src/core/files.asm.
; CF=0: DE:HL = размер в байтах, файл открыт с начала. Для каталога вызвать Disk_Enter.
; CF=1: A=0 если не найдено, иначе A=ошибка. Новый поиск забывает предыдущий файл.
Disk_Find
    ld a,4
    ld (DiskStage),a
    call .find
    ret c
    ret nz
    scf
    ret
.find
    DISK_ENTRY FAT32_FIND
; HL = destination, B = sectors. Preserve native EOF and error flags.
; HL >= #C000, B=1..32 сектора по 512 байтов. HL+512*B <= #10000. Страницу
; окна 3 подключает вызывающий код. Для продолжения задать HL и B повторно.
; CF=1 — ошибка в A, повторить поиск перед чтением. NC/A=0 — успех. NC/A=#0F —
; конец цепочки, данные уже могли поступить. Полезную длину брать из Disk_Find.
Disk_Read
    ld a,5
    ld (DiskStage),a
    DISK_ENTRY FAT32_READ
