; ============================================================
;  room4.inc  -  Ifreet  (I6 Room 4: The Last Loop)
;  code = clue3, clue1, clue2 as one 3-digit number
; ============================================================

; ------------------------------------------------------------
; ROOM4 : play the room
;   IN  : clue1, clue2, clue3 (variables)
;   OUT : DL = 0 escaped, DL = 2 EXIT was clicked
;         carry = 1 time ran out
; ------------------------------------------------------------
ROOM4 PROC
    push ax
    push bx
    push cx
    push si
    push di
    push dx
    mov room, 4
    mov hintused, 0

; --- part 1: build the code ---
;   AL = clue digit, CL = 100 or 10, AX = answer of MUL
;   DX = the code, growing step by step
    mov al, clue3
    mov cl, 100
    mul cl                ; AX = clue3 * 100
    mov dx, ax            ; DX = code so far
    mov al, clue1
    mov cl, 10
    mul cl                ; AX = clue1 * 10
    add dx, ax
    mov al, clue2
    mov ah, 0             ; AX = clue2
    add dx, ax            ; DX = full code
    mov r4_answer, dx

; --- part 2: draw the room ---
;   DI = page of three lines, SI = box or text, BL = colour, DH = row
    call HIDE_MOUSE
    mov di, offset r4_page
    call ROOM_TOP
    mov si, offset r4_panel
    mov bl, CLR_LINE
    call DRAW_FRAME
    mov si, offset r4_text
    mov dh, 6
    mov bl, CLR_TITLE
    call PRINT_CENTER
    call SHOW_MOUSE

; --- part 3: ask until it is right ---
r4_loop:
    mov cl, 3             ; CL = three digits allowed
    call KEYPAD           ; AX = number, DL = button, carry = time out
    jc r4_timeout
    cmp dl, 1
    je r4_ask
    cmp dl, 2
    je r4_leave
    cmp ax, r4_answer
    je r4_right
    mov si, offset r4_wrong
    call WRONG_ANSWER
    jmp r4_loop
r4_ask:
    mov si, offset r4_hint
    call USE_HINT
    jmp r4_loop

r4_right:
    mov ax, 100           ; no clue here, only the points
    call ADD_SCORE
    pop dx
    mov dl, 0
    clc
    jmp r4_end
r4_leave:
    pop dx
    mov dl, 2
    clc
    jmp r4_end
r4_timeout:
    pop dx
    mov dl, 2
    stc
r4_end:
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret
ROOM4 ENDP

r4_answer DW 0            ; the correct code

r4_1  DB 'THE LAST LOOP', 0
r4_2  DB 'The last door has a three-digit lock. You already have every digit.', 0
r4_3  DB 'Enter your clues in this order:', 0
r4_z  DB 0
r4_page DW offset r4_1
        DW offset r4_2
        DW offset r4_3
        DW offset r4_z
        DW 0
r4_panel DB 20, 5, 59, 7
r4_text  DB 'ROOM 3   >   ROOM 1   >   ROOM 2', 0
r4_hint  DB 'Hint: first the word chain, then the clock, then the timeline.', 0
r4_wrong DB 'The lock stays shut. -10 points. Try again.', 0
