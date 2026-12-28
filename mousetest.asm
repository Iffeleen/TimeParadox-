; ============================================================
;  STEP 0 - run this first (S1 mouse and clock test)
;  Shows: column, row, button, ticks. Right click to stop.
; ============================================================
org 100h
    mov ax, 0003h       ; text mode 80x25
    int 10h
    mov ax, 0           ; AX = 0 reset mouse
    int 33h
    mov ax, 1           ; AX = 1 show pointer
    int 33h
again:
    mov ah, 02h         ; AH = 02h move the text cursor
    mov bh, 0           ; BH = page
    mov dx, 0           ; DH = row 0, DL = column 0
    int 10h
    mov ax, 3           ; AX = 3 read the mouse
    int 33h             ; CX = x, DX = y, BX = buttons
    push bx             ; keep the buttons for later
    push dx             ; keep y
    mov ax, cx
    call SHOW           ; x in pixels
    shr ax, 1
    shr ax, 1
    shr ax, 1           ; AX = x / 8 = column
    call SHOW
    pop ax              ; AX = y in pixels
    call SHOW
    shr ax, 1
    shr ax, 1
    shr ax, 1           ; AX = y / 8 = row
    call SHOW
    pop ax              ; AX = buttons (1 = left, 2 = right)
    push ax
    call SHOW
    mov ah, 00h
    int 1Ah             ; DX = ticks, about 18 more every second
    mov ax, dx
    call SHOW
    pop bx              ; BX = buttons
    cmp bx, 2           ; right button stops the test
    jne again
    mov ax, 4C00h
    int 21h

; SHOW : IN AX = number. Prints 5 digits and a space.
;   USES: BX = 10, CX = counter, DX = one digit
SHOW proc
    push ax
    push bx
    push cx
    push dx
    mov bx, 10
    mov cx, 5
sh_split:
    mov dx, 0
    div bx              ; DX = last digit
    push dx             ; digits come out backwards, stack turns them round
    loop sh_split
    mov cx, 5
sh_print:
    pop dx
    add dl, '0'
    mov al, dl
    mov ah, 0Eh         ; AH = 0Eh print the letter in AL
    int 10h
    loop sh_print
    mov al, ' '
    mov ah, 0Eh
    int 10h
    pop dx
    pop cx
    pop bx
    pop ax
    ret
SHOW endp
