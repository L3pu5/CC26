all: build clean

build:
	@as ./main.s -o main.o
	@ld main.o
	strace ./a.out

clean:
	@rm main.o