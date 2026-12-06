# This program takes input and return the product of the three most common.

.intel_syntax noprefix

# Assumptions
# We will use the stack for numbers
# We will designate 2 bytes per number

# For this challenge I decided not to count as I read in the numbers
# I will do a second loop after I read the numbers and do some kind of mess on the stack instead



# Text is mandatory if a section is defined above
.section .text
.global _start


# https://asm-editor.specy.app/documentation/x86

_start:
    # Let's use RBP globally for a single stack 
    mov rbp, rsp
    # Let's allocate 9000 bytes for the input
    sub rsp, 9000
    # allocate an additional 5000 bytes for 2500 numbers
    sub rsp, 5000

    call openFile
    call readFile
    call readNumbers
    # At this point we have numbers at [rbp-14000] +2 per number, each 2 bytes

    # We want to traverse the list of numbers, as a poc let's find the max

    # https://intel.github.io/SDM/instruction/LODS-LODSB-LODSW-LODSD-LODSQ.html
    # https://asm-editor.specy.app/documentation/x86/instruction/lodsq
    # syscall
exit:
    
    xor rax, rax
    xor rdi, rdi
    call traverseNumbers
    call traverseMode
    

    # imul out the result
    shr r8, 16
    shr r9, 16
    shr r10, 16

    mov rax, r8
    mul r9
    mul r10
    mov rdi, rax

    mov rax, 0x3c

    #lea r13, [rip+nNumbers]#[rbp-14000]
    syscall
    ret


# Reads the tallied array and stores the top three in r8,r9,r10
traverseMode:
    #push rax                # pData
    #push rbx                # current asessed numerical value [value | count]
    #push rcx                # Ctr

    # rcx <- Range of numbers [max=999]
    mov rcx, 1000

    # rax <- pData
    lea rax, [rip+data]

    # n = 0
    xor rbx, rbx

    # Set r8,r9,r10 = 0
    xor r8, r8          # Highest
    xor r9, r9          # Middle
    xor r10, r10        # Lowest

    _traverseMode_next:

        # Load the count number into bx

        mov bx, [rax]
        # We now have
        # |0000000000|  n  |   cnt    |
        # | rbx      | ebx |   bh,bl  |


        # if 0, jmp to end
        cmp bx, 0
        je _traverseMode_earlybail_next

        # do a high to low
        cmp bx, r8w
        jl _traverseMode_compareMiddle
        mov r10, r9
        mov r9, r8
        mov r8, rbx
        jmp _traverseMode_earlybail_next

        _traverseMode_compareMiddle:
        cmp bx, r9w
        jl _traverseMode_compareLowest
        mov r10, r9
        mov r9, rbx
        jmp _traverseMode_earlybail_next

        _traverseMode_compareLowest:
        cmp bx, r10w
        jle _traverseMode_earlybail_next
        mov r10, rbx

        _traverseMode_earlybail_next:
            # Increase the count number
            shr ebx, 16
            inc bx
            shl ebx, 16
            # Increment to next ctr
            add rax, 2 # Each element is 2b wide

    loop _traverseMode_next 
    
    #pop rcx
    #pop rbx
    #pop rax
    ret



# Reads each number and tallies it against its index in the data
traverseNumbers:
    push rax                # pRawNumbers    
    push rbx                # pData
    push  rcx               # Ctr
    push  r8                # incomingNumber
    push  r9                # pData buffer
    push  r10               # offset

    lea rax, [rip+nNumbers]
    mov rcx, [rax] # The number of numbers
    
    lea rax, [rbp-14000]
    lea rbx, [rip+data]

    xor r10, r10
    xor r8, r8

    _traverseNumbers_NextNumber:
        mov r8w, [rax]
        # The number we want to increment is at rbx + 2*r8 (since each entry is 2 bytes)
        # Zero-extend r8w to r11
        movzx r11, r8w
        shl r11, 1
        add rbx, r11

        # incw is not encodable in 64-bit? https://intel.github.io/SDM/instruction/INC.html
        mov r9w, [rbx]
        inc r9
        mov [rbx], r9w

        # Zero-extend r8w to r11 again for subtraction
        movzx r11, r8w
        shl r11, 1
        sub rbx, r11

        _traverseNumbers_NextNumber_end:
        add rax, 2

    loop _traverseNumbers_NextNumber

    pop r10
    pop r9                
    pop r8
    pop rcx
    pop rbx
    pop rax
    
    ret


debug_writechar:
    push rax
    push rsi
    push rdi
    push rdx


    mov rdi, 1 # stdout
    mov rdx, 1 # 1 char
    mov rax, 1 # write
    sub rsi, 1
    syscall

    pop rdx
    pop rdi
    pop rsi
    pop rax
    ret

# Now we need to get numbers some home?
readNumbers:
    # keep dataptr in r15
    lea r15, [rip+data]

    # store count of numbers in r8
    xor r8, r8 # nNumbers
    # Keep a pointer to the 'head' of the numbers
    lea r13, [rbp-14000]

    # scratchpad register r9
    xor r9, r9

    # We will use lodb to read each 'byte' character from the source
    lea rsi, [rbp-9000]
    
    xor rax, rax
    readNumbers_next:
        # Load the next candidate    
        lodsb

        # If nullbyte we have finished the buffer
        cmp al, 0
        jz readNumbers_end
        # debugging, write this char
        #call debug_writechar


        # Check if it is the next number character
        cmp al, 0xa # \n
        jne readNumber_not_newline
        # Next number
        # Push the existing number to the stack and increment the nNumbers
        inc r8
        # Store the number
        mov [r13], r9w
        add r13, 2

        # Clear scratch register
        xor r9, r9
        jmp readNumbers_next


        readNumber_not_newline:
        # Use r10 to hold the ascii
        mov r10b, al            # r10b <- '7' (use byte register to avoid sign extension)
        # If there is an existing number in r9, mul by 10
        cmp r9, 0
        je add
            # Scratch rax -> r10
            mov r11, 10 # 0d10     # r11 <- 0d10
            mov rax, r9             # Move the base into r9
            mul r11                 # rax = r9*10
            mov r9, rax             # r9 <- 10*oldR9

        add:
            # Get ASCII ordinal of number
            sub r10b, 0x30 # r10b (ascii -> int)
            movzx r10, r10b # Zero-extend to avoid garbage in upper bits
            add r9, r10         #r9 now contains running total

        jmp readNumbers_next

    readNumbers_end:
        inc r8
        # Store the number
        mov [r13], r9w
        add r13, 2
        lea r9, [rip+nNumbers]
        mov [r9], r8
        ret

    


# https://syscall.sh/x64/read/
readFile:
    # Assume RAX holds the hFile value 
    mov rdi, rax    # Move existing hFile to RDI
    xor rax, rax    # Syscall 0 for read
    lea rsi, [rbp-9000]    # Read buffer of into RBP
    mov rdx, 9000           # sz2---
    syscall
    ret

openFile:
    mov rax, 2 # Open
    lea rdi, [rip+fName_Input]    #  
    xor rsi, rsi            # No flags
    xor rdx, rdx            # mote O_RDONLY
    syscall
    # RAX already holds syscall ret value
    # https://intel.github.io/SDM/instruction/STOS-STOSB-STOSW-STOSD-STOSQ.html
    # lea rdi, [rip+hFile]
    # stosq
    ret


# READWRITE ALLOCATE SECTION
.section bunny, "wa"
    fName_Input: .asciz "./live.input"        # FileName
    hFile: .space 8                             # Handle for hFile
    nNumbers: .space 8                          #
    solveBox: .space 12
    data: .space 4000                           # Sorted data
    