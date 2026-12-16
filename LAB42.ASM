; =====================================================================
;  SYSTEMIC PROGRAMMING - Laboratory work 4.2 "Actions with files"
;  Variant 2 - Rokaiya Akter, group PS24A
;
;  1. Two subdirectory names are entered and created in the current dir.
;  2. A numbered list of *.txt files of the current directory is shown.
;  3. The user selects one file, it is opened.
;  4. A number N is entered; "Rokaiya Akter" is recorded N times.
;  5. The file is copied into both new subdirectories.
;
;  Build (TASM, EXE program):   tasm LAB42.ASM
;                               tlink LAB42.OBJ
;  (in GUI Turbo Assembler: Assemble, Build and Run)
; =====================================================================

.model small                ; EXE program: separate code, data and stack segments
jumps                       ; TASM: automatically fix far conditional jumps
.stack 100h                 ; stack segment, 256 bytes

; ------------------------------ DATA ---------------------------------
.data
msgDir1    db 'Enter the name of the 1st subdirectory: $'
msgDir2    db 'Enter the name of the 2nd subdirectory: $'
msgDirOk   db 'Subdirectory created.', 13, 10, '$'
msgDirErr  db 'Subdirectory was not created (maybe it already exists).', 13, 10, '$'
msgList    db 13, 10, 'TXT files in the current directory:', 13, 10, '$'
msgNoFiles db 'There are no .txt files in the current directory.', 13, 10, '$'
msgChoose  db 'Select the file (enter its number): $'
msgBad     db 'Wrong input, try again.', 13, 10, '$'
msgOpenErr db 'The file cannot be opened.', 13, 10, '$'
msgNum     db 'How many times to record the name (1-99): $'
msgWrErr   db 'Writing to the file failed.', 13, 10, '$'
msgCopied  db 'File copied to: $'
msgCopyErr db 'Copying failed to: $'
msgDone    db 'Done.', 13, 10, '$'
crlf       db 13, 10, '$'

dir1       db 9, ?, 9 dup(0)        ; keyboard buffer (AH=0Ah): max, typed, text
dir2       db 9, ?, 9 dup(0)
numBuf     db 3, ?, 3 dup(0)        ; buffer for the number (2 digits + Enter)

fmask      db '*.txt', 0            ; search mask (ASCIIZ)
dta        db 43 dup(0)             ; Disk Transfer Area, file name is at +1Eh
names      db 9*13 dup(0)           ; table of found names: 9 names x 13 bytes
fcount     db 0                     ; how many files were found
fname      dw ?                     ; address of the selected file name
repCount   dw ?                     ; how many times to record the name
handle     dw ?                     ; handle of the selected (source) file
handle2    dw ?                     ; handle of the copy (destination) file

myName     db 'Rokaiya Akter', 13, 10
nameLen    equ $ - myName           ; length of the recorded text

path       db 24 dup(0)             ; "subdirectory\file.txt", 0
buffer     db 512 dup(?)            ; buffer used while copying

; ------------------------------ CODE ---------------------------------
.code
start:
    ; --- DS must point to the data segment (at start DS = PSP) ---
    mov ax, @data
    mov ds, ax

    ; --- set our own DTA (needed for the file search 4Eh/4Fh) ---
    mov ah, 1Ah
    mov dx, offset dta
    int 21h

    ; --- 1. enter two names and create two subdirectories ---
    mov di, offset msgDir1
    mov si, offset dir1
    call makeDir
    mov di, offset msgDir2
    mov si, offset dir2
    call makeDir

    ; --- 2. show the list of *.txt files ---
    mov ah, 09h
    mov dx, offset msgList
    int 21h

    mov di, offset names            ; DI -> place for the next name
    mov ah, 4Eh                     ; find first file
    mov cx, 0                       ; attribute: normal files
    mov dx, offset fmask
    int 21h
    jc noFiles                      ; CF=1 - nothing found

showFile:
    inc fcount
    mov ah, 02h                     ; print "N. "
    mov dl, fcount
    add dl, '0'
    int 21h
    mov ah, 02h
    mov dl, '.'
    int 21h
    mov ah, 02h
    mov dl, ' '
    int 21h

    mov si, offset dta + 1Eh        ; SI -> found file name (ASCIIZ)
    mov bx, 0
copyName:
    mov dl, [si+bx]                 ; take one character of the name
    mov [di+bx], dl                 ; store it in the table (with the 0)
    cmp dl, 0
    je nameDone
    mov ah, 02h                     ; and print it
    int 21h
    inc bx
    jmp copyName
nameDone:
    call newLine
    add di, 13                      ; next row of the table
    cmp fcount, 9                   ; the table holds 9 names
    je choose
    mov ah, 4Fh                     ; find next file
    int 21h
    jnc showFile                    ; CF=0 - one more file found

    ; --- 3. the user selects a file ---
choose:
    mov ah, 09h
    mov dx, offset msgChoose
    int 21h
    mov ah, 01h                     ; read one character -> AL
    int 21h
    push ax
    call newLine
    pop ax
    sub al, '1'                     ; '1'..'9' -> 0..8
    jb badChoice                    ; less than '1'
    cmp al, fcount
    jb goodChoice                   ; index < number of files
badChoice:
    mov ah, 09h
    mov dx, offset msgBad
    int 21h
    jmp choose
goodChoice:
    mov bl, 13
    mul bl                          ; AX = index * 13
    add ax, offset names
    mov fname, ax                   ; address of the selected name

    mov ah, 3Dh                     ; open the file
    mov al, 2                       ; mode: read and write
    mov dx, fname
    int 21h
    jc openErr
    mov handle, ax

    ; --- 4. enter the number N (decimal, 1..99) ---
askNum:
    mov ah, 09h
    mov dx, offset msgNum
    int 21h
    mov ah, 0Ah
    mov dx, offset numBuf
    int 21h
    call newLine

    mov cl, numBuf[1]               ; CX = number of typed characters
    mov ch, 0
    cmp cx, 0
    je badNum
    mov si, offset numBuf + 2
    mov ax, 0                       ; AX = result
digit:
    mov bl, [si]
    sub bl, '0'                     ; ASCII code -> digit
    jb badNum
    cmp bl, 9
    ja badNum
    mov bh, 0
    mov dx, 10
    mul dx                          ; AX = AX * 10
    add ax, bx                      ; + new digit
    inc si
    loop digit
    cmp ax, 0
    je badNum
    mov repCount, ax
    jmp numOk
badNum:
    mov ah, 09h
    mov dx, offset msgBad
    int 21h
    jmp askNum

numOk:
    ; --- move the file pointer to the end (old text is kept) ---
    mov ah, 42h
    mov al, 2                       ; from the end of the file
    mov bx, handle
    mov cx, 0
    mov dx, 0
    int 21h                         ; DX:AX = size of the file

    ; --- if the old text does not end with a new line, add one ---
    or ax, dx
    jz startWrite                   ; the file is empty
    mov ah, 42h
    mov al, 2
    mov bx, handle
    mov cx, 0FFFFh                  ; CX:DX = -1: one byte before the end
    mov dx, 0FFFFh
    int 21h
    mov ah, 3Fh                     ; read the last byte of the file
    mov bx, handle
    mov cx, 1
    mov dx, offset buffer
    int 21h
    cmp buffer, 0Ah                 ; is it the line feed code?
    je startWrite
    mov ah, 40h                     ; no - write 0Dh, 0Ah first
    mov bx, handle
    mov cx, 2
    mov dx, offset crlf
    int 21h

startWrite:
    ; --- record the name and surname N times ---
    mov cx, repCount
writeName:
    push cx
    mov ah, 40h                     ; write to the file
    mov bx, handle
    mov cx, nameLen
    mov dx, offset myName
    int 21h
    pop cx
    jc writeErr
    loop writeName

    mov ah, 3Eh                     ; close the file
    mov bx, handle
    int 21h

    ; --- 5. copy the file into both subdirectories ---
    mov si, offset dir1 + 2
    call copyFile
    mov si, offset dir2 + 2
    call copyFile

    mov ah, 09h
    mov dx, offset msgDone
    int 21h
    jmp finish

noFiles:
    mov ah, 09h
    mov dx, offset msgNoFiles
    int 21h
    jmp finish
openErr:
    mov ah, 09h
    mov dx, offset msgOpenErr
    int 21h
    jmp finish
writeErr:
    mov ah, 3Eh
    mov bx, handle
    int 21h
    mov ah, 09h
    mov dx, offset msgWrErr
    int 21h

finish:
    mov ah, 4Ch                     ; return to DOS
    mov al, 0
    int 21h

; ---------------------------------------------------------------------
; newLine - moves the cursor to the next line
; ---------------------------------------------------------------------
newLine proc
    mov ah, 09h
    mov dx, offset crlf
    int 21h
    ret
newLine endp

; ---------------------------------------------------------------------
; printZ - prints an ASCIIZ string.  In: SI -> string
; ---------------------------------------------------------------------
printZ proc
pzNext:
    mov dl, [si]
    cmp dl, 0
    je pzEnd
    mov ah, 02h
    int 21h
    inc si
    jmp pzNext
pzEnd:
    ret
printZ endp

; ---------------------------------------------------------------------
; makeDir - asks for a name and creates a subdirectory
; In: DI -> prompt text, SI -> keyboard buffer for AH=0Ah
; ---------------------------------------------------------------------
makeDir proc
mdAsk:
    mov ah, 09h
    mov dx, di
    int 21h
    mov ah, 0Ah                     ; read the name from the keyboard
    mov dx, si
    int 21h
    call newLine
    mov bl, [si+1]                  ; BX = number of typed characters
    mov bh, 0
    cmp bx, 0
    je mdAsk                        ; empty name - ask again
    mov byte ptr [si+bx+2], 0       ; replace Enter (0Dh) by 0 -> ASCIIZ
    mov ah, 39h                     ; create the subdirectory
    lea dx, [si+2]
    int 21h
    jc mdErr
    mov dx, offset msgDirOk
    jmp mdMsg
mdErr:
    mov dx, offset msgDirErr
mdMsg:
    mov ah, 09h
    int 21h
    ret
makeDir endp

; ---------------------------------------------------------------------
; copyFile - copies the selected file into a subdirectory
; In: SI -> ASCIIZ name of the subdirectory
; ---------------------------------------------------------------------
copyFile proc
    ; build the path "subdirectory\file.txt", 0
    mov di, offset path
cpDir:
    mov al, [si]
    cmp al, 0
    je cpSlash
    mov [di], al
    inc si
    inc di
    jmp cpDir
cpSlash:
    mov byte ptr [di], '\'
    inc di
    mov si, fname
cpName:
    mov al, [si]
    mov [di], al
    inc si
    inc di
    cmp al, 0
    jne cpName

    mov ah, 3Dh                     ; open the source file
    mov al, 0                       ; mode: read only
    mov dx, fname
    int 21h
    jc cpErr
    mov handle, ax

    mov ah, 3Ch                     ; create the destination file
    mov cx, 0                       ; normal attribute
    mov dx, offset path
    int 21h
    jc cpErrClose
    mov handle2, ax

cpRead:
    mov ah, 3Fh                     ; read a block from the source
    mov bx, handle
    mov cx, 512
    mov dx, offset buffer
    int 21h
    jc cpClose
    cmp ax, 0                       ; AX = bytes read, 0 - end of file
    je cpClose
    mov cx, ax
    mov ah, 40h                     ; write the block to the copy
    mov bx, handle2
    mov dx, offset buffer
    int 21h
    jc cpClose
    jmp cpRead

cpClose:
    mov ah, 3Eh                     ; close both files
    mov bx, handle2
    int 21h
    mov ah, 3Eh
    mov bx, handle
    int 21h
    mov ah, 09h
    mov dx, offset msgCopied
    int 21h
    jmp cpShow

cpErrClose:
    mov ah, 3Eh
    mov bx, handle
    int 21h
cpErr:
    mov ah, 09h
    mov dx, offset msgCopyErr
    int 21h
cpShow:
    mov si, offset path
    call printZ
    call newLine
    ret
copyFile endp

end start
