; ============================================================
;  mouse.inc  -  Ifreet  (I1 mouse module)
;  HIDE_MOUSE and SHOW_MOUSE are in screen.inc.
; ============================================================

; ------------------------------------------------------------
; MOUSE_INIT : start the mouse and show the pointer
;   IN  : nothing
;   OUT : CF = 0 mouse is ready, CF = 1 no mouse
;   USES: AX = 0 reset mouse   -> AX = 0 back means no mouse
;         AX = 1 show pointer
;         BX = number of buttons (we do not need it)
; ------------------------------------------------------------
MOUSE_INIT proc
    push ax
    push bx
    mov ax, 0           ; AX = 0 reset
    int 33h             ; AX = 0FFFFh found, 0 = not found
    cmp ax, 0
    je  mi_none
    mov ax, 1           ; AX = 1 show pointer
    int 33h
    clc                 ; CF = 0 success
    jmp mi_done
mi_none:
    stc                 ; CF = 1 no mouse
mi_done:
    pop bx              ; POP does not change CF
    pop ax
    ret
MOUSE_INIT endp

; ------------------------------------------------------------
; TO_CELL : change pixels into column and row
;   IN  : CX = x in pixels, DX = y in pixels
;   OUT : CL = column 0 to 79, CH = row 0 to 24
;   One letter is 8 pixels, so divide by 8 = three SHR by 1.
; ------------------------------------------------------------
TO_CELL proc
    push dx
    shr cx, 1
    shr cx, 1
    shr cx, 1           ; CX = x / 8 = column (CL)
    shr dx, 1
    shr dx, 1
    shr dx, 1           ; DX = y / 8 = row
    mov ch, dl          ; CH = row
    pop dx
    ret
TO_CELL endp

; ------------------------------------------------------------
; MOUSE_READ : where is the mouse now?
;   IN  : nothing
;   OUT : CL = column, CH = row
;         BL = 1 left button is down, 0 = not down
;   USES: AX = 3 asks for position and buttons
;         CX = x, DX = y, BX = buttons (from INT 33h)
;         SI = counts up to 20 quick looks
;         AL = holds the button while BX is restored
;   If nothing has changed it looks again, up to 20 times, so
;   the menu does not miss a short click while it is busy.
; ------------------------------------------------------------
MOUSE_READ proc
    push ax
    push dx
    push si
    push bx
    mov si, 20
mr_look:
    mov ax, 3
    int 33h             ; CX = x, DX = y, BX = buttons
    test bl, 1
    jnz mr_down         ; the button is down: answer now
    cmp cx, old_x
    jne mr_ready        ; the mouse moved: answer now
    cmp dx, old_y
    jne mr_ready
    dec si
    jnz mr_look
mr_ready:
    mov old_x, cx
    mov old_y, dx
    jmp mr_answer
mr_down:
    mov old_x, 0FFFFh   ; no real x, so the release is noticed at once
mr_answer:
    call TO_CELL        ; CL = column, CH = row
    mov al, bl
    and al, 1           ; keep bit 0 only = left button
    pop bx              ; BH gets its old value back
    mov bl, al          ; BL = left button
    pop si
    pop dx
    pop ax
    ret
MOUSE_READ endp
old_x DW 0              ; mouse position at the last look, in pixels
old_y DW 0

; ------------------------------------------------------------
; MOUSE_CLICK : wait for one new left click
;   IN  : nothing
;   OUT : CF = 0 clicked: CL = column, CH = row
;         CF = 1 time is over
;   USES: AX = 3 for INT 33h
;         BL = buttons, bit 0 = left button
;         CX = x, DX = y at the moment of the click
;         SI = counts 20 mouse checks between two timer checks
;   First it waits until the button is UP, then until it is
;   DOWN. So holding the button is still only one click.
;   EMU8086 is slow and a click is short, so the waiting loop
;   has only a few instructions. A long loop misses clicks.
; ------------------------------------------------------------
MOUSE_CLICK proc
    push ax
    push bx
    push dx
    push si
mc_wait_up:
    mov ax, 3
    int 33h             ; BX = buttons
    test bl, 1          ; is the left button down?
    jz  mc_ready        ; no, it is up: wait for a new press
    call TIMER_TICK     ; CF = 1 time is over
    jc  mc_done
    jmp mc_wait_up
mc_timer:
    call TIMER_TICK
    jc  mc_done
mc_ready:
    mov si, 20          ; SI = mouse checks before the next timer check
mc_wait_down:
    mov ax, 3
    int 33h             ; CX = x, DX = y, BX = buttons
    test bl, 1
    jnz mc_pressed
    dec si
    jnz mc_wait_down
    jmp mc_timer
mc_pressed:
    call TO_CELL        ; CL = column, CH = row
    clc                 ; CF = 0 real click
mc_done:
    pop si              ; POP does not change CF
    pop dx
    pop bx
    pop ax
    ret
MOUSE_CLICK endp

; ------------------------------------------------------------
; IN_BOX : is the click inside this box?
;   IN  : CL = column, CH = row
;         SI = address of 4 bytes: left, top, right, bottom
;   OUT : CF = 1 inside, CF = 0 outside
;   USES: only compares, no register changes
; ------------------------------------------------------------
IN_BOX proc
    cmp ch, [si+3]      ; [SI+3] = bottom row
    ja  ib_out          ; rows first: most buttons fail here at once
    cmp ch, [si+1]      ; [SI+1] = top row
    jb  ib_out
    cmp cl, [si]        ; [SI]   = left column
    jb  ib_out
    cmp cl, [si+2]      ; [SI+2] = right column
    ja  ib_out
    stc                 ; passed all four tests
    ret
ib_out:
    clc
    ret
IN_BOX endp
