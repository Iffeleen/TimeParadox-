; ============================================================
; ifreet_temp.inc  -  TEMPORARY TEST CODE, NOT PART OF THE GAME
;
; This stands in for Ifreet's modules so that Eshika's screens can be
; tested alone. Delete it when his mouse.inc and main.asm are ready.
; ============================================================

; shared variables (the real ones belong in main.asm)
score    DW 0
timeleft DW 300
setno    DB 0             ; 0, 1 or 2
room     DB 1             ; 1 to 4
clue1    DB 0
clue2    DB 0
clue3    DB 0
hintused DB 0
tmp_tick DW 0

; out: CL = column, CH = row, BL = 1 if the left button is down
MOUSE_READ PROC
    push ax
    push dx
    push bx
    mov ax, 3
    int 33h               ; CX = x, DX = y, BX = buttons
    mov ax, bx
    pop bx                ; get BH back
    mov bl, al
    and bl, 1
    shr cx, 1             ; x / 8 = column
    shr cx, 1
    shr cx, 1
    shr dx, 1             ; y / 8 = row
    shr dx, 1
    shr dx, 1
    mov ch, dl
    pop dx
    pop ax
    ret
MOUSE_READ ENDP

; out: CL = column, CH = row, carry = 1 if time ran out
MOUSE_CLICK PROC
    push bx
tmp_up:
    call TMP_TIMER
    jc tmp_end
    call MOUSE_READ
    cmp bl, 1
    je tmp_up             ; wait until the button is up
tmp_down:
    call TMP_TIMER
    jc tmp_end
    call MOUSE_READ
    cmp bl, 1
    jne tmp_down          ; then wait for a press
    clc
tmp_end:
    pop bx
    ret
MOUSE_CLICK ENDP

; about 18 clock ticks = 1 second.   out: carry = 1 if time ran out
TMP_TIMER PROC
    push ax
    push cx
    push dx
    cmp timeleft, 0
    je tmp_zero
    mov ah, 0
    int 1Ah               ; DX = clock ticks
    mov ax, dx
    sub ax, tmp_tick
    cmp ax, 18
    jb tmp_ok
    mov dx, 0
    mov cx, 18
    div cx                ; AX = seconds since the last look. Drawing can
    push ax               ; take longer than one second in EMU8086.
    mul cx
    add tmp_tick, ax
    pop ax
    cmp ax, timeleft
    jbe tmp_less
    mov ax, timeleft      ; stop at 0
tmp_less:
    sub timeleft, ax
    call HIDE_MOUSE
    call SHOW_TIME
    call SHOW_MOUSE
tmp_ok:
    clc
    jmp tmp_out
tmp_zero:
    stc
tmp_out:
    pop dx
    pop cx
    pop ax
    ret
TMP_TIMER ENDP

; in: CL = column, CH = row, SI = box      out: carry = 1 if inside
IN_BOX PROC
    cmp cl, [si]
    jb tmp_outside
    cmp cl, [si+2]
    ja tmp_outside
    cmp ch, [si+1]
    jb tmp_outside
    cmp ch, [si+3]
    ja tmp_outside
    stc
    ret
tmp_outside:
    clc
    ret
IN_BOX ENDP

; in: AX = points, can be negative. The score never goes below 0.
ADD_SCORE PROC
    push ax
    add ax, score
    cmp ax, 0
    jge tmp_score
    mov ax, 0
tmp_score:
    mov score, ax
    pop ax
    ret
ADD_SCORE ENDP
