; ============================================================
;  room1.inc  -  Ifreet  (I5 Room 1: The Forgotten Clock)
;  start time + minutes = new time. The answer is calculated.
; ============================================================

; ------------------------------------------------------------
; ROOM1 : play the room
;   IN  : setno (variable)
;   OUT : DL = 0 solved, DL = 2 EXIT was clicked
;         carry = 1 time ran out
;         clue1 = last digit of the minutes
; ------------------------------------------------------------
ROOM1 PROC
    push ax
    push bx
    push cx
    push si
    push di
    push dx
    mov room, 1
    mov hintused, 0

; --- part 1: calculate the answer ---
;   BX = puzzle set, picks one value from each list
;   AX = total minutes, then the answer
;   CL = number to multiply or divide by (60, 100, 10)
;   DX = minutes to add
    mov bl, setno
    mov bh, 0             ; BX = 0, 1 or 2
    mov al, r1_hour[bx]   ; AL = start hour
    mov cl, 60
    mul cl                ; AX = AL * CL = the hour in minutes
    mov dl, r1_min[bx]
    mov dh, 0             ; DX = start minutes
    add ax, dx
    mov dl, r1_add[bx]    ; DX = minutes to add
    add ax, dx            ; AX = total minutes

    mov cl, 60
    div cl                ; AL = hour, AH = minutes
    cmp al, 12
    jbe r1_hour_ok
    sub al, 12            ; 13 becomes 1
r1_hour_ok:
    mov dl, ah            ; DX = minutes (keep them, MUL changes AH)
    mov cl, 100
    mul cl                ; AX = hour * 100
    add ax, dx            ; AX = hour * 100 + minutes
    mov r1_answer, ax

    mov ax, dx            ; AX = minutes
    mov cl, 10
    div cl                ; AL = first digit, AH = last digit
    mov clue1, ah

; --- part 2: put the numbers into the text ---
;   AL = number, DI = where its two digits go
    mov al, r1_hour[bx]
    mov di, offset r1_text
    call TWO_DIGITS
    mov al, r1_min[bx]
    mov di, offset r1_text + 3
    call TWO_DIGITS
    mov al, r1_add[bx]
    mov di, offset r1_text + 10
    call TWO_DIGITS

; --- part 3: draw the room ---
;   DI = page of three lines, SI = box or text, BL = colour, DH = row
    call HIDE_MOUSE
    mov di, offset r1_page
    call ROOM_TOP
    mov si, offset r1_panel
    mov bl, CLR_LINE
    call DRAW_FRAME
    mov si, offset r1_text
    mov dh, 6
    mov bl, CLR_TITLE
    call PRINT_CENTER
    call SHOW_MOUSE

; --- part 4: ask until it is right ---
r1_loop:
    mov cl, 4             ; CL = four digits allowed
    call KEYPAD           ; AX = number, DL = button, carry = time out
    jc r1_timeout
    cmp dl, 1
    je r1_ask             ; DL = 1 HINT
    cmp dl, 2
    je r1_leave           ; DL = 2 EXIT
    cmp ax, r1_answer     ; DL = 0 ENTER
    je r1_right
    mov si, offset r1_wrong
    call WRONG_ANSWER
    jmp r1_loop
r1_ask:
    mov si, offset r1_hint ; SI = hint text
    call USE_HINT
    jmp r1_loop

r1_right:
    mov ax, 100           ; AX = points
    call ADD_SCORE
    mov al, clue1         ; AL = clue digit to show
    call ROOM_SOLVED      ; carry = 1 time ran out
    jc r1_timeout
    pop dx
    mov dl, 0
    clc
    jmp r1_end
r1_leave:
    pop dx
    mov dl, 2
    clc
    jmp r1_end
r1_timeout:
    pop dx
    mov dl, 2
    stc
r1_end:
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret
ROOM1 ENDP

; ------------------------------------------------------------
; TWO_DIGITS : write a number as two letters, 8 becomes '08'
;   IN  : AL = number 0 to 99, DI = address to write to
;   OUT : two letters at [DI]
;   USES: AH = 0, CL = 10, then AL = first digit, AH = last digit
; ------------------------------------------------------------
TWO_DIGITS PROC
    push ax
    push cx
    mov ah, 0
    mov cl, 10
    div cl                ; AL = first digit, AH = last digit
    add al, '0'           ; 5 becomes '5'
    add ah, '0'
    mov [di], al
    mov [di+1], ah
    pop cx
    pop ax
    ret
TWO_DIGITS ENDP

;            set A  B   C
r1_hour   DB 10, 8, 11    ; start hour
r1_min    DB 45, 50, 50   ; start minutes
r1_add    DB 50, 77, 98   ; minutes to add
r1_answer DW 0            ; 11:35 is kept as 1135

r1_1  DB 'THE FORGOTTEN CLOCK', 0
r1_2  DB 'An old clock stopped long ago. Move it forward to open the door.', 0
r1_3  DB 'What time will it show? Click four digits: for 01:05 click 0 1 0 5.', 0
r1_z  DB 0
r1_page DW offset r1_1
        DW offset r1_2
        DW offset r1_3
        DW offset r1_z
        DW 0
r1_panel DB 20, 5, 59, 7
r1_text  DB '00:00  +  00 minutes  =  ? ? : ? ?', 0
r1_hint  DB 'Hint: 60 minutes make 1 hour. After 12 comes 1.', 0
r1_wrong DB 'The clock does not move. -10 points. Try again.', 0
